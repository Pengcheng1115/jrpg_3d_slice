extends CanvasLayer
class_name R35GrowthMenuUI

## Round 35 Bright Sunlit B+ ("晴空海风琉璃 · 明亮版") 5-Module Growth & Inventory Menu.
##
## Modules:
##   1. overview   — 总览与等级 (4-hero rail, portrait showcase, EXP/Bonus EXP, 6-stat bars, SP allocator)
##   2. equipment  — 装备与晶石 (8-slot graphical PNG icon grid, 2 chime gems, set resonance, live delta picker)
##   3. skills     — 战技与天赋 (4 active arts + talent art with graphical icons, WP upgrade, 3x3 passive tree)
##   4. items      — 五类行囊与干粮 (5 categories w/ graphical icons, field use, F1-F4 quickbar, 3-slot pouch)
##   5. party_save — 编队与存档 (3 active + 1 reserve squad swap & leader switch, autosave + 3 atomic save slots)

signal menu_closed
signal squad_changed
signal save_loaded

const TABS: Array[Dictionary] = [
	{"id": "overview", "label": "总览与等级"},
	{"id": "equipment", "label": "装备与晶石"},
	{"id": "skills", "label": "战技与天赋"},
	{"id": "items", "label": "五类行囊与干粮"},
	{"id": "party_save", "label": "编队与存档"},
]

const STAT_META: Array[Dictionary] = [
	{"key": "max_hp", "label": "最大生命", "cap": 900.0, "step_label": "+14", "allocatable": true},
	{"key": "atk", "label": "物理攻击", "cap": 180.0, "step_label": "+2", "allocatable": true},
	{"key": "mag", "label": "以太魔力", "cap": 180.0, "step_label": "+2", "allocatable": true},
	{"key": "def", "label": "物理防御", "cap": 150.0, "step_label": "+2", "allocatable": true},
	{"key": "agi", "label": "身法敏捷", "cap": 90.0, "step_label": "+1", "allocatable": true},
	{"key": "crit", "label": "暴击概率", "cap": 0.65, "step_label": "", "allocatable": false},
]

const ITEM_CATS: Array[Dictionary] = [
	{"id": "consumable", "label": "回复药剂"},
	{"id": "tactical", "label": "战备投掷"},
	{"id": "pouch", "label": "风味干粮盒"},
	{"id": "material", "label": "锻造素材"},
	{"id": "key", "label": "重要珍藏"},
]

const SAVE_SLOTS: Array[Dictionary] = [
	{"id": "autosave", "label": "自动存档", "path": "user://windbell_r35_autosave.json", "manual": false},
	{"id": "slot_0", "label": "冒险记录 I", "path": "user://windbell_r35_save_0.json", "manual": true},
	{"id": "slot_1", "label": "冒险记录 II", "path": "user://windbell_r35_save_1.json", "manual": true},
	{"id": "slot_2", "label": "冒险记录 III", "path": "user://windbell_r35_save_2.json", "manual": true},
]

const FONT_REG_PATH: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_MED_PATH: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
const FONT_NUM_PATH: String = "res://assets/fonts/round5_ui/Bitter-Bold.ttf"
const FONT_TITLE_PATH: String = "res://assets/fonts/round5_ui/MaShanZheng-Regular.ttf"

# Bright Sunlit B+ (晴空海风琉璃 · 明亮版) Palette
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
var _font_title: Font = null

var _root: Control = null
var _backdrop: ColorRect = null
var _main_panel: PanelContainer = null
var _header_gold_lbl: Label = null
var _header_bonus_lbl: Label = null
var _tab_buttons: Dictionary = {}
var _body_host: Control = null
var _feedback_lbl: Label = null

var _menu_open: bool = false
var _active_tab: String = "overview"
var _selected_hero_id: String = "aren"
var _selected_equip_slot: String = "weapon" # or "gem_0", "gem_1"
var _inspected_eq_id: String = ""
var _inspected_gem_id: String = ""
var _selected_art_slot: int = 0 # 0..3 active, 4 talent
var _selected_item_cat: String = "consumable"
var _selected_item_id: String = ""
var _item_target_hero_id: String = "aren"
var _last_feedback: String = "轻点页签或按 [Q / E] 切换养成模块，[Esc] 返回探索"
var _last_feedback_ok: bool = true
var _rebuilding: bool = false

# Live diagnostic references
var _equip_slot_icon_rects: Dictionary = {} # slot_id -> TextureRect
var _gem_slot_icon_rects: Dictionary = {} # "gem_0"/"gem_1" -> TextureRect
var _picker_icon_rects: Array[TextureRect] = []


func _init() -> void:
	layer = 32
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
		if not order.is_empty() and not order.has(_item_target_hero_id):
			_item_target_hero_id = _rpg.get_leader_id()
	if _menu_open:
		_rebuild_current_tab()


func open_tab(tab_id: String = "overview") -> void:
	_active_tab = _normalize_tab_id(tab_id)
	_menu_open = true
	visible = true
	if _root != null:
		_root.visible = true
	if _rpg != null:
		var order: Array[String] = _rpg.get_hero_order()
		if not order.is_empty() and not order.has(_selected_hero_id):
			_selected_hero_id = order[0]
		if not order.has(_item_target_hero_id):
			_item_target_hero_id = _rpg.get_leader_id()
	_apply_responsive_layout()
	_rebuild_current_tab()


func close_menu() -> void:
	if not _menu_open and not visible:
		return
	_menu_open = false
	visible = false
	if _root != null:
		_root.visible = false
	menu_closed.emit()


func is_menu_open() -> bool:
	return _menu_open


func get_active_tab() -> String:
	return _active_tab


func get_ui_diagnostics() -> Dictionary:
	var vp_rect: Rect2 = get_viewport().get_visible_rect() if get_viewport() != null else Rect2(0.0, 0.0, 1920.0, 1080.0)
	if vp_rect.size.x <= 1.0 or vp_rect.size.y <= 1.0:
		vp_rect = Rect2(0.0, 0.0, 1920.0, 1080.0)

	var vis_icons: int = 0
	if _main_panel != null and is_instance_valid(_main_panel):
		vis_icons = _count_visible_icons(_main_panel)

	var eq_icon_ok: int = 0
	for slot_key_v: Variant in _equip_slot_icon_rects.keys():
		var tr: TextureRect = _equip_slot_icon_rects[slot_key_v] as TextureRect
		if tr != null and is_instance_valid(tr) and tr.is_visible_in_tree() and tr.texture != null and tr.texture.get_width() > 0:
			eq_icon_ok += 1

	var gem_icon_ok: int = 0
	for gem_key_v: Variant in _gem_slot_icon_rects.keys():
		var tr2: TextureRect = _gem_slot_icon_rects[gem_key_v] as TextureRect
		if tr2 != null and is_instance_valid(tr2) and tr2.is_visible_in_tree() and tr2.texture != null and tr2.texture.get_width() > 0:
			gem_icon_ok += 1

	var picker_icon_ok: int = 0
	for tr3: TextureRect in _picker_icon_rects:
		if tr3 != null and is_instance_valid(tr3) and tr3.texture != null and tr3.texture.get_width() > 0:
			picker_icon_ok += 1

	var offscreen: Array[String] = []
	if _menu_open and _main_panel != null and is_instance_valid(_main_panel):
		_collect_offscreen_controls(_main_panel, vp_rect, offscreen, false)

	return {
		"is_open": _menu_open,
		"active_tab": _active_tab,
		"selected_hero": _selected_hero_id,
		"selected_equip_slot": _selected_equip_slot,
		"visible_icon_count": vis_icons,
		"equip_slot_icon_count": eq_icon_ok,
		"gem_slot_icon_count": gem_icon_ok,
		"picker_icon_count": picker_icon_ok,
		"all_equip_slots_have_icons": eq_icon_ok == 8,
		"offscreen_controls": offscreen,
		"offscreen_count": offscreen.size(),
		"viewport_size": [int(vp_rect.size.x), int(vp_rect.size.y)],
		"frame_rect": [
			roundi(_main_panel.position.x),
			roundi(_main_panel.position.y),
			roundi(_main_panel.size.x),
			roundi(_main_panel.size.y),
		] if _main_panel != null else [0, 0, 0, 0],
	}


func _input(event: InputEvent) -> void:
	if not _menu_open:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var kc: int = kev.keycode
	if kc == KEY_ESCAPE or kc == KEY_TAB or kc == KEY_M:
		close_menu()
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
			var idx: int = kc - KEY_1
			if idx >= 0 and idx < order.size():
				_select_hero(order[idx])
				get_viewport().set_input_as_handled()


func _normalize_tab_id(tab_id: String) -> String:
	var low: String = tab_id.strip_edges().to_lower()
	match low:
		"overview", "status", "level":
			return "overview"
		"equipment", "equip", "gear":
			return "equipment"
		"skills", "arts", "talent", "passives":
			return "skills"
		"items", "bag", "inventory", "pouch":
			return "items"
		"party_save", "party", "squad", "save", "system":
			return "party_save"
		_:
			return "overview"


func _cycle_tab(delta: int) -> void:
	var cur_idx: int = 0
	for i: int in range(TABS.size()):
		if str(TABS[i]["id"]) == _active_tab:
			cur_idx = i
			break
	var next_idx: int = posmod(cur_idx + delta, TABS.size())
	open_tab(str(TABS[next_idx]["id"]))


func _on_rpg_state_changed(_section: String) -> void:
	if _menu_open and not _rebuilding:
		call_deferred("_deferred_refresh")


func _deferred_refresh() -> void:
	if _menu_open and not _rebuilding:
		_rebuild_current_tab()


func _load_fonts() -> void:
	if _font_reg == null and ResourceLoader.exists(FONT_REG_PATH):
		_font_reg = ResourceLoader.load(FONT_REG_PATH) as Font
	if _font_med == null and ResourceLoader.exists(FONT_MED_PATH):
		_font_med = ResourceLoader.load(FONT_MED_PATH) as Font
	if _font_num == null and ResourceLoader.exists(FONT_NUM_PATH):
		_font_num = ResourceLoader.load(FONT_NUM_PATH) as Font
	if _font_title == null and ResourceLoader.exists(FONT_TITLE_PATH):
		_font_title = ResourceLoader.load(FONT_TITLE_PATH) as Font
	if _font_med == null:
		_font_med = _font_reg
	if _font_reg == null:
		_font_reg = _font_med


func _build_shell() -> void:
	_root = Control.new()
	_root.name = "R35GrowthMenuRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	if _ui_theme != null:
		_ui_theme.apply_global_theme(_root)

	_backdrop = ColorRect.new()
	_backdrop.name = "SunlitGlassBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COL_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_backdrop)

	_main_panel = PanelContainer.new()
	_main_panel.name = "GrowthMainPanel"
	_main_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_PANEL_BG, COL_BORDER_SKY, 2, 16, 18, 14))
	_root.add_child(_main_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(root_vbox)

	# Top Header & 5-Module Navigation Bar
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 12, 14, 10))
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(top_bar)

	var top_hbox: HBoxContainer = HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	top_bar.add_child(top_hbox)

	var brand_icon: TextureRect = _make_icon_rect(_resolve_icon("ui_windbell"), 40)
	top_hbox.add_child(brand_icon)

	var brand_vbox: VBoxContainer = VBoxContainer.new()
	brand_vbox.add_theme_constant_override("separation", 1)
	top_hbox.add_child(brand_vbox)
	brand_vbox.add_child(_make_label("晨风冒险手札", 22, COL_INK, true, false))
	brand_vbox.add_child(_make_label("晴空琉璃养成总览", 12, COL_MUTED, false, false))

	var nav_hbox: HBoxContainer = HBoxContainer.new()
	nav_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_hbox.add_theme_constant_override("separation", 8)
	top_hbox.add_child(nav_hbox)

	var q_hint: Label = _make_label("[Q]", 13, COL_MUTED, true, true)
	q_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nav_hbox.add_child(q_hint)

	_tab_buttons.clear()
	for tab_def: Dictionary in TABS:
		var tid: String = str(tab_def["id"])
		var btn: Button = _make_action_button(str(tab_def["label"]), false, Vector2(158.0, 42.0), 15)
		btn.pressed.connect(func() -> void:
			open_tab(tid)
		)
		nav_hbox.add_child(btn)
		_tab_buttons[tid] = btn

	var e_hint: Label = _make_label("[E]", 13, COL_MUTED, true, true)
	e_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nav_hbox.add_child(e_hint)

	var econ_vbox: VBoxContainer = VBoxContainer.new()
	econ_vbox.add_theme_constant_override("separation", 2)
	econ_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.add_child(econ_vbox)

	_header_gold_lbl = _make_label("金币 680 G", 15, COL_GOLD_TEXT, true, false)
	_header_gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	econ_vbox.add_child(_header_gold_lbl)

	_header_bonus_lbl = _make_label("奖励经验 160 EXP", 12, COL_ACCENT_SKY, true, false)
	_header_bonus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	econ_vbox.add_child(_header_bonus_lbl)

	var close_btn: Button = _make_action_button("关闭 [Esc]", false, Vector2(114.0, 42.0), 14)
	close_btn.pressed.connect(close_menu)
	top_hbox.add_child(close_btn)

	# Body Container
	_body_host = Control.new()
	_body_host.name = "BodyHost"
	_body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_host.clip_contents = true
	root_vbox.add_child(_body_host)

	# Bottom Feedback & Key Hint Strip
	var foot_panel: PanelContainer = PanelContainer.new()
	foot_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 8, 12, 6))
	foot_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(foot_panel)

	var foot_hbox: HBoxContainer = HBoxContainer.new()
	foot_hbox.add_theme_constant_override("separation", 16)
	foot_panel.add_child(foot_hbox)

	_feedback_lbl = _make_label(_last_feedback, 14, COL_INK_SEC, true, false)
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_hbox.add_child(_feedback_lbl)

	var key_lbl: Label = _make_label("[Q / E] 切换页签  |  [1-4] 切换同伴  |  [Esc] 关闭界面", 13, COL_MUTED, false, false)
	foot_hbox.add_child(key_lbl)


func _apply_responsive_layout() -> void:
	if _main_panel == null or not is_instance_valid(_main_panel):
		return
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1920.0, 1080.0)
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		vp_sz = Vector2(1920.0, 1080.0)
	var target_w: float = clampf(vp_sz.x - 96.0, minf(1180.0, vp_sz.x - 24.0), 2120.0)
	var target_h: float = clampf(vp_sz.y - 60.0, minf(740.0, vp_sz.y - 24.0), 1280.0)
	_main_panel.position = Vector2(roundf((vp_sz.x - target_w) * 0.5), roundf((vp_sz.y - target_h) * 0.5))
	_main_panel.size = Vector2(target_w, target_h)


func _set_feedback(msg: String, ok: bool = true) -> void:
	_last_feedback = msg
	_last_feedback_ok = ok
	if _feedback_lbl != null and is_instance_valid(_feedback_lbl):
		_feedback_lbl.text = msg
		_feedback_lbl.add_theme_color_override("font_color", COL_POS_GREEN if ok else COL_NEG_CORAL)


func _select_hero(hid: String) -> void:
	if _selected_hero_id == hid:
		return
	_selected_hero_id = hid
	_inspected_eq_id = ""
	_inspected_gem_id = ""
	_rebuild_current_tab()


func _rebuild_current_tab() -> void:
	if _body_host == null or not is_instance_valid(_body_host):
		return
	_rebuilding = true
	_equip_slot_icon_rects.clear()
	_gem_slot_icon_rects.clear()
	_picker_icon_rects.clear()

	# Update top tab buttons & header counters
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

	match _active_tab:
		"overview":
			_build_tab_overview()
		"equipment":
			_build_tab_equipment()
		"skills":
			_build_tab_skills()
		"items":
			_build_tab_items()
		"party_save":
			_build_tab_party_save()
		_:
			_build_tab_overview()

	_rebuilding = false


# ============================================================================
# Shared Hero Rail Builder
# ============================================================================

func _build_hero_rail(parent: Control, width_px: float = 248.0) -> void:
	var rail_panel: PanelContainer = PanelContainer.new()
	rail_panel.custom_minimum_size = Vector2(width_px, 0.0)
	rail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 12, 10, 10))
	parent.add_child(rail_panel)

	var rail_vbox: VBoxContainer = VBoxContainer.new()
	rail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_vbox.add_theme_constant_override("separation", 8)
	rail_panel.add_child(rail_vbox)

	rail_vbox.add_child(_make_label("队伍成员 [1-4]", 15, COL_INK_SEC, true, false))

	var squad: Array[String] = _rpg.get_active_squad()
	var leader_id: String = _rpg.get_leader_id()
	var order: Array[String] = _rpg.get_hero_order()

	for idx: int in range(order.size()):
		var hid: String = order[idx]
		var st: Dictionary = _rpg.get_hero_stats(hid)
		var is_sel: bool = (hid == _selected_hero_id)
		var is_leader: bool = (hid == leader_id)
		var in_squad: bool = squad.has(hid)

		var bg: Color = Color(1.0, 0.992, 0.960, 0.98) if is_sel else COL_CARD_BG
		var bd: Color = COL_BORDER_GOLD if is_sel else COL_BORDER_SKY
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_box(bg, bd, 2 if is_sel else 1, 10, 10, 8))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rail_vbox.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var port_frame: PanelContainer = PanelContainer.new()
		port_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		port_frame.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_GOLD if is_leader else COL_BORDER_SKY, 1, 8, 2, 2))
		row.add_child(port_frame)

		var port: TextureRect = _make_icon_rect(_resolve_portrait(hid), 48)
		port_frame.add_child(port)

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 3)
		row.add_child(info_v)

		var top_line: HBoxContainer = HBoxContainer.new()
		top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_line.add_theme_constant_override("separation", 5)
		info_v.add_child(top_line)

		var role_ic: TextureRect = _make_icon_rect(_resolve_role_icon(str(st.get("role", "attacker"))), 18)
		top_line.add_child(role_ic)

		var nm: Label = _make_label(str(st.get("name_zh", hid)), 16, COL_INK, true, false)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_line.add_child(nm)

		var badge_txt: String = "队长" if is_leader else ("出战" if in_squad else "替补")
		var badge_col: Color = COL_GOLD_TEXT if is_leader else (COL_HP_GREEN if in_squad else COL_MUTED)
		top_line.add_child(_make_label(badge_txt, 12, badge_col, true, false))

		var lv_hp_line: HBoxContainer = HBoxContainer.new()
		lv_hp_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv_hp_line.add_theme_constant_override("separation", 6)
		info_v.add_child(lv_hp_line)

		lv_hp_line.add_child(_make_label("Lv.%d" % int(st.get("level", 1)), 13, COL_ACCENT_SKY, true, true))
		var hp_val: int = int(st.get("hp", 0))
		var max_hp: int = maxi(1, int(st.get("max_hp", 1)))
		var hp_lbl: Label = _make_label("%d/%d" % [hp_val, max_hp], 12, COL_INK_SEC, false, true)
		hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lv_hp_line.add_child(hp_lbl)

		var bar: ProgressBar = _make_progress_bar(float(hp_val), float(max_hp), COL_HP_GREEN, 6.0)
		info_v.add_child(bar)

		var cap_hid: String = hid
		var click_btn: Button = _make_overlay_click_button(func() -> void:
			_select_hero(cap_hid)
		)
		card.add_child(click_btn)


# ============================================================================
# Tab 1: Overview & Level (`overview`)
# ============================================================================

func _build_tab_overview() -> void:
	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 12)
	_body_host.add_child(hbox)

	_build_hero_rail(hbox, 250.0)

	var st: Dictionary = _rpg.get_hero_stats(_selected_hero_id)
	var rec: Dictionary = _rpg.get_hero_record(_selected_hero_id)
	var hid: String = _selected_hero_id
	var lv: int = int(st.get("level", 1))
	var exp_val: int = int(st.get("exp", 0))
	var exp_next: int = int(st.get("exp_next", 100))

	# Center Hero Showcase
	var center_scroll: ScrollContainer = _make_scroll_container()
	center_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_child(center_scroll)

	var center_v: VBoxContainer = VBoxContainer.new()
	center_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_theme_constant_override("separation", 12)
	center_scroll.add_child(center_v)

	# Hero Identity Banner
	var hero_banner: PanelContainer = PanelContainer.new()
	hero_banner.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_GOLD, 2, 14, 16, 14))
	hero_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_child(hero_banner)

	var banner_h: HBoxContainer = HBoxContainer.new()
	banner_h.add_theme_constant_override("separation", 16)
	hero_banner.add_child(banner_h)

	var big_port_box: PanelContainer = PanelContainer.new()
	big_port_box.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_GOLD, 2, 12, 6, 6))
	banner_h.add_child(big_port_box)
	big_port_box.add_child(_make_icon_rect(_resolve_portrait(hid), 136))

	var bio_v: VBoxContainer = VBoxContainer.new()
	bio_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bio_v.add_theme_constant_override("separation", 6)
	banner_h.add_child(bio_v)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	bio_v.add_child(name_row)

	name_row.add_child(_make_icon_rect(_resolve_role_icon(str(st.get("role", "attacker"))), 28))
	name_row.add_child(_make_label(str(st.get("name_zh", hid)), 28, COL_INK, true, false))
	name_row.add_child(_make_pill_badge(str(st.get("title_zh", "")), COL_SKY_STRIP, COL_ACCENT_SKY))
	name_row.add_child(_make_pill_badge(str(st.get("role_zh", "")), Color(0.98, 0.94, 0.85, 1.0), COL_GOLD_TEXT))

	var lv_row: HBoxContainer = HBoxContainer.new()
	lv_row.add_theme_constant_override("separation", 14)
	bio_v.add_child(lv_row)

	lv_row.add_child(_make_label("Lv.%d" % lv, 22, COL_ACCENT_SKY, true, true))
	var exp_txt: String = "已满级" if exp_next <= 0 else "EXP %d / %d" % [exp_val, exp_next]
	lv_row.add_child(_make_label(exp_txt, 14, COL_INK_SEC, true, false))
	var bonus_pool: int = _rpg.get_bonus_exp_pool()
	var bonus_pill: PanelContainer = _make_pill_badge("宿营奖励经验池: %d EXP (旅馆可结算)" % bonus_pool, Color(0.99, 0.95, 0.84, 1.0), COL_GOLD_TEXT)
	lv_row.add_child(bonus_pill)

	var exp_ratio_max: float = float(maxi(1, exp_next)) if exp_next > 0 else 1.0
	var exp_ratio_cur: float = float(exp_val) if exp_next > 0 else 1.0
	bio_v.add_child(_make_progress_bar(exp_ratio_cur, exp_ratio_max, COL_ACCENT_SKY, 10.0))

	var res_row: HBoxContainer = HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 12)
	bio_v.add_child(res_row)
	res_row.add_child(_make_pill_badge("武技点 WP: %d" % int(st.get("wp", 0)), COL_SUBCARD_BG, COL_TEAL))
	res_row.add_child(_make_pill_badge("天赋点 SP: %d" % int(st.get("sp", 0)), COL_SUBCARD_BG, COL_ACCENT_SKY))
	res_row.add_child(_make_pill_badge("未分配潜能点: %d" % int(st.get("free_potential_pts", 0)), Color(0.91, 0.98, 0.94, 1.0), COL_POS_GREEN))

	# Active Set Bonuses Card
	var set_card: PanelContainer = PanelContainer.new()
	set_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 14, 12))
	set_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_child(set_card)

	var set_v: VBoxContainer = VBoxContainer.new()
	set_v.add_theme_constant_override("separation", 6)
	set_card.add_child(set_v)
	set_v.add_child(_make_label("激活套装共鸣", 17, COL_INK, true, false))

	var active_sets: Array = st.get("active_sets", []) as Array
	if active_sets.is_empty():
		set_v.add_child(_make_label("暂未激活套装共鸣（穿戴 2 件 / 4 件同系列装备可触发额外增益）", 14, COL_MUTED, false, false))
	else:
		for s_v: Variant in active_sets:
			var sdict: Dictionary = s_v as Dictionary
			var sname: String = str(sdict.get("name_zh", ""))
			var pcs: int = int(sdict.get("pieces", 0))
			var bonuses: Array = sdict.get("bonuses", []) as Array
			var b_descs: Array[String] = []
			for bv: Variant in bonuses:
				b_descs.append(str((bv as Dictionary).get("desc_zh", "")))
			set_v.add_child(_make_label("%s (%d 件)  —  %s" % [sname, pcs, " | ".join(b_descs)], 14, COL_POS_GREEN, true, false))

	# Active Flavor Pouch Buffs Card
	var pouch_card: PanelContainer = PanelContainer.new()
	pouch_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 14, 12))
	pouch_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_child(pouch_card)

	var pouch_v: VBoxContainer = VBoxContainer.new()
	pouch_v.add_theme_constant_override("separation", 6)
	pouch_card.add_child(pouch_v)
	pouch_v.add_child(_make_label("全队风味干粮盒增益", 17, COL_INK, true, false))

	var pouch_buffs: Array = st.get("pouch_buffs_active", []) as Array
	if pouch_buffs.is_empty():
		pouch_v.add_child(_make_label("干粮盒尚未放置点心，可在「五类行囊与干粮」页签放入海港美食获得持续属性加成", 14, COL_MUTED, false, false))
	else:
		for pb_v: Variant in pouch_buffs:
			var pb: Dictionary = pb_v as Dictionary
			var pid: String = str(pb.get("item_id", ""))
			var pdef: Dictionary = _rpg.get_item_def(pid)
			var p_row: HBoxContainer = HBoxContainer.new()
			p_row.add_theme_constant_override("separation", 10)
			pouch_v.add_child(p_row)
			p_row.add_child(_make_icon_rect(_resolve_item_icon(pdef), 34))
			var rem_sec: int = maxi(0, roundi(float(pb.get("remaining_sec", 0.0))))
			var mins: int = rem_sec / 60
			var secs: int = rem_sec % 60
			var p_txt: String = "%s  (剩余 %02d:%02d)  —  %s" % [str(pb.get("name_zh", pid)), mins, secs, _format_mods_list(pb.get("mods", []) as Array)]
			var plbl: Label = _make_label(p_txt, 14, COL_INK_SEC, true, false)
			plbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p_row.add_child(plbl)

	# Combat Effects Summary Card
	var ce_card: PanelContainer = PanelContainer.new()
	ce_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 14, 12))
	ce_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_child(ce_card)

	var ce_v: VBoxContainer = VBoxContainer.new()
	ce_v.add_theme_constant_override("separation", 6)
	ce_card.add_child(ce_v)
	ce_v.add_child(_make_label("晶石与被动战斗词条", 17, COL_INK, true, false))

	var ce_map: Dictionary = st.get("combat_effects", {}) as Dictionary
	var ce_lines: Array[String] = _format_combat_effects(ce_map)
	if ce_lines.is_empty():
		ce_v.add_child(_make_label("当前未激活特殊战斗词条，镶嵌音律晶石或点亮被动树可解锁暴击/破衡/吸血等特效", 14, COL_MUTED, false, false))
	else:
		for line_s: String in ce_lines:
			ce_v.add_child(_make_label(line_s, 14, COL_ACCENT_SKY, true, false))

	# Right Column: 6-Stat Bars & Live Potential (SP) Allocator
	var stat_panel: PanelContainer = PanelContainer.new()
	stat_panel.custom_minimum_size = Vector2(476.0, 0.0)
	stat_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stat_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 14, 16, 14))
	hbox.add_child(stat_panel)

	var stat_scroll: ScrollContainer = _make_scroll_container()
	stat_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stat_panel.add_child(stat_scroll)

	var stat_v: VBoxContainer = VBoxContainer.new()
	stat_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_v.add_theme_constant_override("separation", 10)
	stat_scroll.add_child(stat_v)

	var free_pot: int = int(st.get("free_potential_pts", 0))
	var alloc_map: Dictionary = rec.get("allocated_potential", {}) as Dictionary

	var st_head: HBoxContainer = HBoxContainer.new()
	st_head.add_theme_constant_override("separation", 8)
	stat_v.add_child(st_head)
	var st_title: Label = _make_label("六维属性与潜能点分配", 18, COL_INK, true, false)
	st_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_head.add_child(st_title)
	st_head.add_child(_make_pill_badge("剩余潜能点: %d" % free_pot, Color(0.91, 0.98, 0.94, 1.0) if free_pot > 0 else COL_SUBCARD_BG, COL_POS_GREEN if free_pot > 0 else COL_MUTED))

	for sm: Dictionary in STAT_META:
		var skey: String = str(sm["key"])
		var slabel: String = str(sm["label"])
		var cap_v: float = float(sm["cap"])
		var raw_v: float = float(st.get(skey, 0.0))
		var val_str: String = _format_stat_value(skey, raw_v)
		var pts_used: int = int(alloc_map.get(skey, 0))

		var sbox: PanelContainer = PanelContainer.new()
		sbox.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 10, 12, 8))
		sbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_v.add_child(sbox)

		var sv: VBoxContainer = VBoxContainer.new()
		sv.add_theme_constant_override("separation", 5)
		sbox.add_child(sv)

		var sr_top: HBoxContainer = HBoxContainer.new()
		sr_top.add_theme_constant_override("separation", 8)
		sv.add_child(sr_top)

		var lbl_k: Label = _make_label(slabel, 15, COL_INK, true, false)
		lbl_k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sr_top.add_child(lbl_k)

		if pts_used > 0:
			sr_top.add_child(_make_label("潜能 +%d点" % pts_used, 12, COL_ACCENT_SKY, true, false))

		var lbl_num: Label = _make_label(val_str, 18, COL_INK, true, true)
		sr_top.add_child(lbl_num)

		if bool(sm["allocatable"]):
			var add_btn: Button = _make_action_button("+1 (%s)" % str(sm["step_label"]), free_pot > 0, Vector2(92.0, 28.0), 13)
			add_btn.disabled = (free_pot <= 0)
			var cap_skey: String = skey
			var cap_slabel: String = slabel
			add_btn.pressed.connect(func() -> void:
				if _rpg.allocate_potential(hid, cap_skey, 1):
					_set_feedback("已为 %s 分配 1 点【%s】潜能" % [str(st.get("name_zh", hid)), cap_slabel], true)
					_rebuild_current_tab()
				else:
					_set_feedback("潜能点不足", false)
			)
			sr_top.add_child(add_btn)

		var fill_col: Color = COL_HP_GREEN if skey == "max_hp" else (COL_ACCENT_GOLD if skey == "crit" else COL_ACCENT_SKY)
		sv.add_child(_make_progress_bar(minf(raw_v, cap_v), cap_v, fill_col, 8.0))

	var pot_hint: Label = _make_label("每次升级获得 2 点自由潜能点；若需重新规划可前往「晨风大圣堂」免费洗点。", 13, COL_MUTED, false, false)
	pot_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat_v.add_child(pot_hint)


# ============================================================================
# Tab 2: 8-Slot Graphical Equipment & 2 Chime Gems (`equipment`)
# ============================================================================

func _build_tab_equipment() -> void:
	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 12)
	_body_host.add_child(hbox)

	_build_hero_rail(hbox, 238.0)

	var hid: String = _selected_hero_id
	var hero_stats: Dictionary = _rpg.get_hero_stats(hid)
	var hero_rec: Dictionary = _rpg.get_hero_record(hid)
	var equipped_map: Dictionary = _rpg.get_equipped_map(hid)
	var owned_eq: Dictionary = _rpg.get_owned_equipment()
	var owned_gems: Dictionary = _rpg.get_owned_gems()
	var slot_labels: Dictionary = _rpg.get_equip_slot_labels()
	var slots_order: Array[String] = ["weapon", "offhand", "head", "body", "hands", "feet", "acc1", "acc2"]
	var hero_gems: Array = hero_rec.get("gems", ["", ""]) as Array

	# Center Column: 8-Slot Graphical Grid + 2 Gems + Set Resonance
	var center_scroll: ScrollContainer = _make_scroll_container()
	center_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_child(center_scroll)

	var center_v: VBoxContainer = VBoxContainer.new()
	center_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_theme_constant_override("separation", 10)
	center_scroll.add_child(center_v)

	# Action Toolbar
	var bar_panel: PanelContainer = PanelContainer.new()
	bar_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 10, 12, 8))
	bar_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_child(bar_panel)

	var bar_h: HBoxContainer = HBoxContainer.new()
	bar_h.add_theme_constant_override("separation", 10)
	bar_panel.add_child(bar_h)

	var eq_head_lbl: Label = _make_label("%s · 八槽位装备与晶石配置" % str(hero_stats.get("name_zh", hid)), 18, COL_INK, true, false)
	eq_head_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_h.add_child(eq_head_lbl)

	var auto_btn: Button = _make_action_button("一键最优", true, Vector2(118.0, 36.0), 14)
	auto_btn.pressed.connect(func() -> void:
		var res: Dictionary = _rpg.auto_equip_best(hid)
		if bool(res.get("ok", false)):
			var chg: Dictionary = res.get("changed_slots", {}) as Dictionary
			_set_feedback("已为 %s 自动匹配最优装备（更新 %d 处槽位）" % [str(hero_stats.get("name_zh", hid)), chg.size()], true)
		_rebuild_current_tab()
	)
	bar_h.add_child(auto_btn)

	var unequip_btn: Button = _make_action_button("卸下当前", false, Vector2(104.0, 36.0), 14)
	unequip_btn.pressed.connect(func() -> void:
		if _selected_equip_slot.begins_with("gem_"):
			var g_idx: int = int(_selected_equip_slot.split("_")[1])
			var r_gem: Dictionary = _rpg.unsocket_gem(hid, g_idx)
			_set_feedback("已卸下晶石槽 %d" % (g_idx + 1), bool(r_gem.get("ok", false)))
		else:
			var r_eq: Dictionary = _rpg.unequip_item(hid, _selected_equip_slot)
			_set_feedback("已卸下 %s 槽位装备" % str(slot_labels.get(_selected_equip_slot, _selected_equip_slot)), bool(r_eq.get("ok", false)))
		_inspected_eq_id = ""
		_inspected_gem_id = ""
		_rebuild_current_tab()
	)
	bar_h.add_child(unequip_btn)

	# 8-Slot Graphical Equipment Grid (2 Columns x 4 Rows)
	var eq_grid: GridContainer = GridContainer.new()
	eq_grid.columns = 2
	eq_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_grid.add_theme_constant_override("h_separation", 10)
	eq_grid.add_theme_constant_override("v_separation", 10)
	center_v.add_child(eq_grid)

	for slot_id: String in slots_order:
		var eq_id: String = str(equipped_map.get(slot_id, ""))
		var eq_def: Dictionary = _rpg.get_equipment_def(eq_id) if eq_id != "" else {}
		var rarity: String = str(eq_def.get("rarity", "common")) if eq_id != "" else "common"
		var is_sel: bool = (_selected_equip_slot == slot_id)
		var enh_lv: int = int((owned_eq.get(eq_id, {}) as Dictionary).get("enhance_lv", 0)) if eq_id != "" else 0

		var slot_card: PanelContainer = PanelContainer.new()
		slot_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_card.custom_minimum_size = Vector2(0.0, 86.0)
		if _ui_theme != null:
			slot_card.add_theme_stylebox_override("panel", _ui_theme.make_menu_slot_style(rarity, is_sel))
		else:
			slot_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_GOLD if is_sel else COL_BORDER_SKY, 2 if is_sel else 1, 10, 10, 8))
		eq_grid.add_child(slot_card)

		var slot_row: HBoxContainer = HBoxContainer.new()
		slot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_row.add_theme_constant_override("separation", 10)
		slot_card.add_child(slot_row)

		var rar_col: Color = _resolve_rarity_color(rarity)
		var icon_frame: PanelContainer = PanelContainer.new()
		icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_frame.custom_minimum_size = Vector2(60.0, 60.0)
		icon_frame.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, rar_col, 2, 10, 4, 4))
		slot_row.add_child(icon_frame)

		var icon_tex: TextureRect = _make_icon_rect(_resolve_slot_equipment_icon(slot_id, eq_def), 50)
		if eq_id == "":
			icon_tex.modulate = Color(1.0, 1.0, 1.0, 0.36)
		icon_frame.add_child(icon_tex)
		_equip_slot_icon_rects[slot_id] = icon_tex

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 2)
		slot_row.add_child(info_v)

		var head_line: HBoxContainer = HBoxContainer.new()
		head_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head_line.add_theme_constant_override("separation", 6)
		info_v.add_child(head_line)

		var sl_lbl: Label = _make_label(str(slot_labels.get(slot_id, slot_id)), 12, COL_MUTED, true, false)
		sl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head_line.add_child(sl_lbl)

		if enh_lv > 0:
			head_line.add_child(_make_label("+%d" % enh_lv, 13, COL_GOLD_TEXT, true, true))

		var eq_name_str: String = str(eq_def.get("name_zh", "（未装备）")) if eq_id != "" else "（未装备）"
		var nm_col: Color = COL_INK if eq_id != "" else COL_MUTED
		var eq_nm: Label = _make_label(eq_name_str, 15, nm_col, true, false)
		eq_nm.clip_text = true
		info_v.add_child(eq_nm)

		var mod_txt: String = _format_eq_summary(eq_def, enh_lv) if eq_id != "" else "点击右侧列表穿戴装备"
		var mod_lbl: Label = _make_label(mod_txt, 12, COL_ACCENT_SKY if eq_id != "" else COL_MUTED, false, false)
		mod_lbl.clip_text = true
		info_v.add_child(mod_lbl)

		var cap_slot: String = slot_id
		slot_card.add_child(_make_overlay_click_button(func() -> void:
			_selected_equip_slot = cap_slot
			_inspected_eq_id = ""
			_inspected_gem_id = ""
			_rebuild_current_tab()
		))

	# 2 Chime Gem Sockets
	center_v.add_child(_make_label("音律晶石镶嵌（共 2 槽 · 点击切换左侧晶石列表）", 15, COL_INK_SEC, true, false))
	var gem_grid: GridContainer = GridContainer.new()
	gem_grid.columns = 2
	gem_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gem_grid.add_theme_constant_override("h_separation", 10)
	center_v.add_child(gem_grid)

	for g_idx: int in range(2):
		var g_slot_key: String = "gem_%d" % g_idx
		var gid: String = str(hero_gems[g_idx]) if g_idx < hero_gems.size() else ""
		var gdef: Dictionary = _rpg.get_gem_def(gid) if gid != "" else {}
		var is_gsel: bool = (_selected_equip_slot == g_slot_key)
		var g_rar: String = str(gdef.get("rarity", "common")) if gid != "" else "common"

		var g_card: PanelContainer = PanelContainer.new()
		g_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g_card.custom_minimum_size = Vector2(0.0, 82.0)
		if _ui_theme != null:
			g_card.add_theme_stylebox_override("panel", _ui_theme.make_menu_slot_style(g_rar, is_gsel))
		else:
			g_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_GOLD if is_gsel else COL_BORDER_SKY, 2 if is_gsel else 1, 10, 10, 8))
		gem_grid.add_child(g_card)

		var g_row: HBoxContainer = HBoxContainer.new()
		g_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g_row.add_theme_constant_override("separation", 10)
		g_card.add_child(g_row)

		var g_frame: PanelContainer = PanelContainer.new()
		g_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g_frame.custom_minimum_size = Vector2(54.0, 54.0)
		g_frame.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, _resolve_rarity_color(g_rar), 2, 27, 4, 4))
		g_row.add_child(g_frame)

		var g_icon: TextureRect = _make_icon_rect(_resolve_slot_gem_icon(gdef), 44)
		if gid == "":
			g_icon.modulate = Color(1.0, 1.0, 1.0, 0.36)
		g_frame.add_child(g_icon)
		_gem_slot_icon_rects[g_slot_key] = g_icon

		var g_info: VBoxContainer = VBoxContainer.new()
		g_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g_info.add_theme_constant_override("separation", 2)
		g_row.add_child(g_info)

		g_info.add_child(_make_label("晶石槽 %d" % (g_idx + 1), 12, COL_MUTED, true, false))
		g_info.add_child(_make_label(str(gdef.get("name_zh", "（未镶嵌晶石）")) if gid != "" else "（未镶嵌晶石）", 15, COL_INK if gid != "" else COL_MUTED, true, false))
		var g_desc: Label = _make_label(str(gdef.get("desc_zh", "点击右侧列表镶嵌晶石")) if gid != "" else "点击右侧列表镶嵌晶石", 12, COL_TEAL if gid != "" else COL_MUTED, false, false)
		g_desc.clip_text = true
		g_info.add_child(g_desc)

		var cap_gkey: String = g_slot_key
		g_card.add_child(_make_overlay_click_button(func() -> void:
			_selected_equip_slot = cap_gkey
			_inspected_eq_id = ""
			_inspected_gem_id = ""
			_rebuild_current_tab()
		))

	# Set Resonance Card
	var res_card: PanelContainer = PanelContainer.new()
	res_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 12, 10))
	res_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_v.add_child(res_card)

	var res_v: VBoxContainer = VBoxContainer.new()
	res_v.add_theme_constant_override("separation", 4)
	res_card.add_child(res_v)
	res_v.add_child(_make_label("套装共鸣总览", 15, COL_INK, true, false))

	var sets_list: Array = _rpg.get_active_sets(hid)
	if sets_list.is_empty():
		res_v.add_child(_make_label("穿戴同系列 2 件 / 4 件装备可激活套装额外战力加成", 13, COL_MUTED, false, false))
	else:
		for s_v: Variant in sets_list:
			var sdict: Dictionary = s_v as Dictionary
			var b_texts: Array[String] = []
			for bv: Variant in (sdict.get("bonuses", []) as Array):
				b_texts.append(str((bv as Dictionary).get("desc_zh", "")))
			res_v.add_child(_make_label("%s %d/4  |  %s" % [str(sdict.get("name_zh", "")), int(sdict.get("pieces", 0)), " ; ".join(b_texts)], 13, COL_POS_GREEN, true, false))

	# Right Column: Inspector + Live Green/Red Delta + Picker List
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(540.0, 0.0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 14, 12))
	hbox.add_child(right_panel)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_v)

	if _selected_equip_slot.begins_with("gem_"):
		_build_gem_picker_inspector(right_v, hid, hero_gems, owned_gems)
	else:
		_build_equipment_picker_inspector(right_v, hid, hero_stats, equipped_map, owned_eq, slot_labels)


func _build_equipment_picker_inspector(
	right_v: VBoxContainer,
	hid: String,
	hero_stats: Dictionary,
	equipped_map: Dictionary,
	owned_eq: Dictionary,
	slot_labels: Dictionary
) -> void:
	var slot_id: String = _selected_equip_slot
	var slot_zh: String = str(slot_labels.get(slot_id, slot_id))
	var cur_eq_id: String = str(equipped_map.get(slot_id, ""))
	var hero_lv: int = int(hero_stats.get("level", 1))
	var db_eq_map: Dictionary = (_rpg.get_database().get("equipment", {}) as Dictionary)

	# Collect compatible owned equipment for this slot
	var candidates: Array[Dictionary] = []
	var eq_keys: Array[String] = []
	for k_v: Variant in owned_eq.keys():
		eq_keys.append(str(k_v))
	eq_keys.sort()

	for cand_id: String in eq_keys:
		var own_entry: Dictionary = owned_eq[cand_id] as Dictionary
		if int(own_entry.get("count", 0)) <= 0 or not db_eq_map.has(cand_id):
			continue
		var edef: Dictionary = db_eq_map[cand_id] as Dictionary
		var eslot: String = str(edef.get("slot", ""))
		var slot_match: bool = (eslot == slot_id) or ((slot_id == "acc1" or slot_id == "acc2") and (eslot == "acc" or eslot == "acc1" or eslot == "acc2"))
		if not slot_match:
			continue
		var usable: Array = edef.get("usable_by", []) as Array
		if not usable.is_empty() and not usable.has(hid):
			continue
		candidates.append({
			"id": cand_id,
			"def": edef,
			"count": int(own_entry.get("count", 0)),
			"enhance_lv": int(own_entry.get("enhance_lv", 0)),
		})

	if _inspected_eq_id == "" or not db_eq_map.has(_inspected_eq_id):
		if cur_eq_id != "":
			_inspected_eq_id = cur_eq_id
		elif not candidates.is_empty():
			_inspected_eq_id = str(candidates[0]["id"])

	right_v.add_child(_make_label("可选装备 — %s (%d 件)" % [slot_zh, candidates.size()], 17, COL_INK, true, false))

	# Live Stat Delta Comparison Card
	var cmp_card: PanelContainer = PanelContainer.new()
	cmp_card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_GOLD, 1, 10, 12, 10))
	cmp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_child(cmp_card)

	var cmp_v: VBoxContainer = VBoxContainer.new()
	cmp_v.add_theme_constant_override("separation", 8)
	cmp_card.add_child(cmp_v)

	if _inspected_eq_id != "" and db_eq_map.has(_inspected_eq_id):
		var idef: Dictionary = db_eq_map[_inspected_eq_id] as Dictionary
		var i_enh: int = int((owned_eq.get(_inspected_eq_id, {}) as Dictionary).get("enhance_lv", 0))
		var i_rar: String = str(idef.get("rarity", "common"))

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 10)
		cmp_v.add_child(top_r)

		var i_frame: PanelContainer = PanelContainer.new()
		i_frame.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, _resolve_rarity_color(i_rar), 2, 10, 4, 4))
		top_r.add_child(i_frame)
		i_frame.add_child(_make_icon_rect(_resolve_slot_equipment_icon(slot_id, idef), 48))

		var i_meta: VBoxContainer = VBoxContainer.new()
		i_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		i_meta.add_theme_constant_override("separation", 2)
		top_r.add_child(i_meta)

		var title_s: String = str(idef.get("name_zh", _inspected_eq_id))
		if i_enh > 0:
			title_s += " +%d" % i_enh
		i_meta.add_child(_make_label(title_s, 16, COL_INK, true, false))
		var i_desc: Label = _make_label(str(idef.get("desc_zh", "")), 12, COL_INK_SEC, false, false)
		i_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		i_meta.add_child(i_desc)

		var is_cur_equipped: bool = (_inspected_eq_id == cur_eq_id)
		var req_lv: int = int(idef.get("level_req", 1))
		var equip_act: Button = _make_action_button("卸下" if is_cur_equipped else "装备", not is_cur_equipped, Vector2(90.0, 38.0), 14)
		equip_act.disabled = (not is_cur_equipped and hero_lv < req_lv)
		var cap_eid: String = _inspected_eq_id
		equip_act.pressed.connect(func() -> void:
			if is_cur_equipped:
				var ures: Dictionary = _rpg.unequip_item(hid, slot_id)
				_set_feedback("已卸下 %s" % title_s, bool(ures.get("ok", false)))
			else:
				var eres: Dictionary = _rpg.equip_item(hid, slot_id, cap_eid)
				if bool(eres.get("ok", false)):
					_set_feedback("已为 %s 装备【%s】" % [str(hero_stats.get("name_zh", hid)), title_s], true)
				else:
					_set_feedback("无法装备：%s" % _translate_reason(str(eres.get("reason", ""))), false)
			_rebuild_current_tab()
		)
		top_r.add_child(equip_act)

		# 6-Stat Delta Grid
		var delta: Dictionary = _rpg.preview_equip_delta(hid, slot_id, _inspected_eq_id)
		var dgrid: GridContainer = GridContainer.new()
		dgrid.columns = 3
		dgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dgrid.add_theme_constant_override("h_separation", 8)
		dgrid.add_theme_constant_override("v_separation", 4)
		cmp_v.add_child(dgrid)

		for sm: Dictionary in STAT_META:
			var skey: String = str(sm["key"])
			var cur_val: float = float(hero_stats.get(skey, 0.0))
			var d_val: float = float(delta.get(skey, 0.0))
			var next_val: float = cur_val + d_val
			var d_col: Color = COL_MUTED
			var d_tag: String = ""
			if skey == "crit":
				if d_val > 0.0005:
					d_col = COL_POS_GREEN
					d_tag = " (+%.1f%%)" % (d_val * 100.0)
				elif d_val < -0.0005:
					d_col = COL_NEG_CORAL
					d_tag = " (%.1f%%)" % (d_val * 100.0)
				dgrid.add_child(_make_label("暴击 %s → %s%s" % [_format_stat_value(skey, cur_val), _format_stat_value(skey, next_val), d_tag], 12, d_col, d_tag != "", false))
			else:
				var d_i: int = roundi(d_val)
				if d_i > 0:
					d_col = COL_POS_GREEN
					d_tag = " (+%d)" % d_i
				elif d_i < 0:
					d_col = COL_NEG_CORAL
					d_tag = " (%d)" % d_i
				var short_lbl: String = str(sm["label"]).right(2)
				dgrid.add_child(_make_label("%s %d → %d%s" % [short_lbl, roundi(cur_val), roundi(next_val), d_tag], 12, d_col, d_tag != "", false))
	else:
		cmp_v.add_child(_make_label("暂无符合该槽位的已拥有装备，可前往锻造铺或海港市集购入。", 14, COL_MUTED, false, false))

	# Picker List
	var list_scroll: ScrollContainer = _make_scroll_container()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(list_scroll)

	var list_v: VBoxContainer = VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 6)
	list_scroll.add_child(list_v)

	for c_entry: Dictionary in candidates:
		var cid: String = str(c_entry["id"])
		var cdef: Dictionary = c_entry["def"] as Dictionary
		var c_enh: int = int(c_entry["enhance_lv"])
		var c_cnt: int = int(c_entry["count"])
		var c_rar: String = str(cdef.get("rarity", "common"))
		var is_worn_here: bool = (cid == cur_eq_id)
		var is_sel_row: bool = (cid == _inspected_eq_id)
		var worn_other: String = _find_who_wears_equipment(cid, hid, slot_id)
		var free_copies: int = c_cnt - _count_total_equipped_elsewhere(cid, hid, slot_id)
		var req_lv: int = int(cdef.get("level_req", 1))

		var row_card: PanelContainer = PanelContainer.new()
		row_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _ui_theme != null:
			row_card.add_theme_stylebox_override("panel", _ui_theme.make_menu_slot_style(c_rar, is_sel_row))
		else:
			row_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_GOLD if is_sel_row else COL_BORDER_SKY, 2 if is_sel_row else 1, 10, 10, 8))
		list_v.add_child(row_card)

		var r_h: HBoxContainer = HBoxContainer.new()
		r_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_h.add_theme_constant_override("separation", 10)
		row_card.add_child(r_h)

		var r_icon_box: PanelContainer = PanelContainer.new()
		r_icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_icon_box.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, _resolve_rarity_color(c_rar), 1, 8, 3, 3))
		r_h.add_child(r_icon_box)

		var r_icon: TextureRect = _make_icon_rect(_resolve_slot_equipment_icon(slot_id, cdef), 42)
		r_icon_box.add_child(r_icon)
		_picker_icon_rects.append(r_icon)

		var r_info: VBoxContainer = VBoxContainer.new()
		r_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_info.add_theme_constant_override("separation", 2)
		r_h.add_child(r_info)

		var title_t: String = str(cdef.get("name_zh", cid))
		if c_enh > 0:
			title_t += " +%d" % c_enh
		if is_worn_here:
			title_t += "  [已装备]"
		elif free_copies <= 0 and worn_other != "":
			title_t += "  [%s穿戴中]" % worn_other
		elif req_lv > hero_lv:
			title_t += "  [需Lv.%d]" % req_lv

		var title_lbl: Label = _make_label(title_t, 14, COL_INK, true, false)
		title_lbl.clip_text = true
		r_info.add_child(title_lbl)
		r_info.add_child(_make_label(_format_eq_summary(cdef, c_enh) + "  |  库存 %d" % maxi(0, free_copies), 12, COL_ACCENT_SKY, false, false))

		var act_btn: Button = _make_action_button("已装备" if is_worn_here else "装备", not is_worn_here and free_copies > 0 and hero_lv >= req_lv, Vector2(78.0, 34.0), 13)
		act_btn.disabled = is_worn_here or (free_copies <= 0) or (hero_lv < req_lv)
		var cap_cid: String = cid
		var cap_cname: String = str(cdef.get("name_zh", cid))
		act_btn.pressed.connect(func() -> void:
			_inspected_eq_id = cap_cid
			var res: Dictionary = _rpg.equip_item(hid, slot_id, cap_cid)
			if bool(res.get("ok", false)):
				_set_feedback("已为 %s 装备【%s】" % [str(hero_stats.get("name_zh", hid)), cap_cname], true)
			else:
				_set_feedback("无法装备：%s" % _translate_reason(str(res.get("reason", ""))), false)
			_rebuild_current_tab()
		)
		r_h.add_child(act_btn)

		var preview_btn: Button = _make_overlay_click_button(func() -> void:
			_inspected_eq_id = cap_cid
			_rebuild_current_tab()
		)
		row_card.add_child(preview_btn)
		r_h.move_to_front()


func _build_gem_picker_inspector(
	right_v: VBoxContainer,
	hid: String,
	hero_gems: Array,
	owned_gems: Dictionary
) -> void:
	var g_idx: int = int(_selected_equip_slot.split("_")[1])
	var cur_gid: String = str(hero_gems[g_idx]) if g_idx < hero_gems.size() else ""
	var db_gems: Dictionary = (_rpg.get_database().get("chime_gems", {}) as Dictionary)

	var gem_keys: Array[String] = []
	for gk_v: Variant in owned_gems.keys():
		var gk: String = str(gk_v)
		if int(owned_gems[gk_v]) > 0 and db_gems.has(gk):
			gem_keys.append(gk)
	gem_keys.sort()

	if _inspected_gem_id == "" or not db_gems.has(_inspected_gem_id):
		if cur_gid != "":
			_inspected_gem_id = cur_gid
		elif not gem_keys.is_empty():
			_inspected_gem_id = gem_keys[0]

	right_v.add_child(_make_label("音律晶石库 — 晶石槽 %d (%d 枚)" % [g_idx + 1, gem_keys.size()], 17, COL_INK, true, false))

	if _inspected_gem_id != "" and db_gems.has(_inspected_gem_id):
		var gdef: Dictionary = db_gems[_inspected_gem_id] as Dictionary
		var cmp_card: PanelContainer = PanelContainer.new()
		cmp_card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_GOLD, 1, 10, 12, 10))
		right_v.add_child(cmp_card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		cmp_card.add_child(row)

		row.add_child(_make_icon_rect(_resolve_slot_gem_icon(gdef), 46))
		var gv: VBoxContainer = VBoxContainer.new()
		gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gv.add_theme_constant_override("separation", 2)
		row.add_child(gv)
		gv.add_child(_make_label(str(gdef.get("name_zh", _inspected_gem_id)), 16, COL_INK, true, false))
		var gd: Label = _make_label(str(gdef.get("desc_zh", "")), 13, COL_TEAL, false, false)
		gd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gv.add_child(gd)

	var scroll: ScrollContainer = _make_scroll_container()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(scroll)

	var list_v: VBoxContainer = VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 6)
	scroll.add_child(list_v)

	for gid: String in gem_keys:
		var gdef: Dictionary = db_gems[gid] as Dictionary
		var own_cnt: int = int(owned_gems.get(gid, 0))
		var used_else: int = _count_socketed_gems_elsewhere(gid, hid, g_idx)
		var free_cnt: int = own_cnt - used_else
		var is_cur: bool = (gid == cur_gid)
		var rar: String = str(gdef.get("rarity", "common"))

		var row_card: PanelContainer = PanelContainer.new()
		row_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _ui_theme != null:
			row_card.add_theme_stylebox_override("panel", _ui_theme.make_menu_slot_style(rar, gid == _inspected_gem_id))
		else:
			row_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 10, 10, 8))
		list_v.add_child(row_card)

		var rh: HBoxContainer = HBoxContainer.new()
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_theme_constant_override("separation", 10)
		row_card.add_child(rh)

		var r_icon: TextureRect = _make_icon_rect(_resolve_slot_gem_icon(gdef), 42)
		rh.add_child(r_icon)
		_picker_icon_rects.append(r_icon)

		var rv: VBoxContainer = VBoxContainer.new()
		rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.add_theme_constant_override("separation", 2)
		rh.add_child(rv)

		var tag: String = " [已镶嵌]" if is_cur else (" [可用 %d]" % maxi(0, free_cnt))
		rv.add_child(_make_label(str(gdef.get("name_zh", gid)) + tag, 14, COL_INK, true, false))
		var gdl: Label = _make_label(str(gdef.get("desc_zh", "")), 12, COL_INK_SEC, false, false)
		gdl.clip_text = true
		rv.add_child(gdl)

		var btn: Button = _make_action_button("已镶嵌" if is_cur else "镶嵌", not is_cur and free_cnt > 0, Vector2(78.0, 34.0), 13)
		btn.disabled = is_cur or free_cnt <= 0
		var cap_gid: String = gid
		var cap_gnm: String = str(gdef.get("name_zh", gid))
		btn.pressed.connect(func() -> void:
			_inspected_gem_id = cap_gid
			var sres: Dictionary = _rpg.socket_gem(hid, g_idx, cap_gid)
			if bool(sres.get("ok", false)):
				_set_feedback("已镶嵌音律晶石【%s】" % cap_gnm, true)
			else:
				_set_feedback("无法镶嵌：%s" % _translate_reason(str(sres.get("reason", ""))), false)
			_rebuild_current_tab()
		)
		rh.add_child(btn)

		row_card.add_child(_make_overlay_click_button(func() -> void:
			_inspected_gem_id = cap_gid
			_rebuild_current_tab()
		))
		rh.move_to_front()


# ============================================================================
# Tab 3: Arts & 3-Branch Passive Skill Tree (`skills`)
# ============================================================================

func _build_tab_skills() -> void:
	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 12)
	_body_host.add_child(hbox)

	_build_hero_rail(hbox, 238.0)

	var hid: String = _selected_hero_id
	var hero_stats: Dictionary = _rpg.get_hero_stats(hid)
	var arts_state: Dictionary = _rpg.get_hero_arts_state(hid)
	var active_slots: Array[String] = []
	for av: Variant in (arts_state.get("active_slots", []) as Array):
		active_slots.append(str(av))
	var talent_art_id: String = str(arts_state.get("talent_art", ""))
	var unlocked_arts: Array[String] = []
	for uv: Variant in (arts_state.get("unlocked", []) as Array):
		unlocked_arts.append(str(uv))
	var unlocked_passives: Array[String] = []
	for pv: Variant in (arts_state.get("unlocked_passives", []) as Array):
		unlocked_passives.append(str(pv))
	var wp_avail: int = int(hero_stats.get("wp", 0))
	var sp_avail: int = int(hero_stats.get("sp", 0))

	var main_scroll: ScrollContainer = _make_scroll_container()
	main_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_child(main_scroll)

	var main_v: VBoxContainer = VBoxContainer.new()
	main_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_v.add_theme_constant_override("separation", 12)
	main_scroll.add_child(main_v)

	# Header bar
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 10, 14, 10))
	main_v.add_child(top_bar)

	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 12)
	top_bar.add_child(top_h)
	var ttl: Label = _make_label("%s · 战技配置与三系天赋星盘" % str(hero_stats.get("name_zh", hid)), 18, COL_INK, true, false)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(ttl)
	top_h.add_child(_make_pill_badge("可用武技点 WP: %d" % wp_avail, COL_SUBCARD_BG, COL_TEAL))
	top_h.add_child(_make_pill_badge("可用天赋点 SP: %d" % sp_avail, Color(0.99, 0.95, 0.84, 1.0), COL_GOLD_TEXT))

	# Upper Split: Left (4 Active Arts + 1 Talent Art) | Right (Selected Upgrade + 6 Unlocked Arts Deck)
	var upper_h: HBoxContainer = HBoxContainer.new()
	upper_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upper_h.add_theme_constant_override("separation", 12)
	main_v.add_child(upper_h)

	var deck_panel: PanelContainer = PanelContainer.new()
	deck_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 12, 12))
	upper_h.add_child(deck_panel)

	var deck_v: VBoxContainer = VBoxContainer.new()
	deck_v.add_theme_constant_override("separation", 8)
	deck_panel.add_child(deck_v)
	deck_v.add_child(_make_label("出战战技槽 [J / K / L / U] 与天赋奥义 [I]", 15, COL_INK_SEC, true, false))

	var art_grid: GridContainer = GridContainer.new()
	art_grid.columns = 2
	art_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_grid.add_theme_constant_override("h_separation", 8)
	art_grid.add_theme_constant_override("v_separation", 8)
	deck_v.add_child(art_grid)

	var slot_keys_zh: Array[String] = ["槽位 1 [J]", "槽位 2 [K]", "槽位 3 [L]", "槽位 4 [U]"]
	for a_idx: int in range(4):
		var aid: String = active_slots[a_idx] if a_idx < active_slots.size() else ""
		var eff: Dictionary = _rpg.get_art_effective_data(hid, aid) if aid != "" else {}
		var is_sel_art: bool = (_selected_art_slot == a_idx)
		var acard: PanelContainer = _build_art_slot_card(slot_keys_zh[a_idx], eff, is_sel_art, false)
		art_grid.add_child(acard)
		var cap_idx: int = a_idx
		acard.add_child(_make_overlay_click_button(func() -> void:
			_selected_art_slot = cap_idx
			_rebuild_current_tab()
		))

	# Talent Art Banner
	if talent_art_id != "":
		var teff: Dictionary = _rpg.get_art_effective_data(hid, talent_art_id)
		var tcard: PanelContainer = _build_art_slot_card("天赋奥义 [I]", teff, _selected_art_slot == 4, true)
		deck_v.add_child(tcard)
		tcard.add_child(_make_overlay_click_button(func() -> void:
			_selected_art_slot = 4
			_rebuild_current_tab()
		))

	# Right Upper: Upgrade + Swap from 6 Unlockable Arts
	var art_insp_panel: PanelContainer = PanelContainer.new()
	art_insp_panel.custom_minimum_size = Vector2(560.0, 0.0)
	art_insp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_insp_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 12, 12))
	upper_h.add_child(art_insp_panel)

	var art_insp_v: VBoxContainer = VBoxContainer.new()
	art_insp_v.add_theme_constant_override("separation", 8)
	art_insp_panel.add_child(art_insp_v)

	var sel_art_id: String = talent_art_id if _selected_art_slot == 4 else (active_slots[_selected_art_slot] if _selected_art_slot < active_slots.size() else "")
	if sel_art_id != "":
		var sel_eff: Dictionary = _rpg.get_art_effective_data(hid, sel_art_id)
		var sel_lv: int = int(sel_eff.get("level", 1))
		var max_lv: int = int(sel_eff.get("max_level", 5))
		var next_wp: int = int(sel_eff.get("next_wp_cost", -1))

		var upg_card: PanelContainer = PanelContainer.new()
		upg_card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_GOLD, 1, 10, 12, 10))
		art_insp_v.add_child(upg_card)

		var upg_h: HBoxContainer = HBoxContainer.new()
		upg_h.add_theme_constant_override("separation", 10)
		upg_card.add_child(upg_h)
		upg_h.add_child(_make_icon_rect(_resolve_art_icon(sel_eff), 48))

		var upg_v: VBoxContainer = VBoxContainer.new()
		upg_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		upg_v.add_theme_constant_override("separation", 2)
		upg_h.add_child(upg_v)
		upg_v.add_child(_make_label("%s  (Lv.%d / %d)" % [str(sel_eff.get("name_zh", sel_art_id)), sel_lv, max_lv], 16, COL_INK, true, false))
		var dlbl: Label = _make_label(str(sel_eff.get("desc_zh", "")), 12, COL_INK_SEC, false, false)
		dlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		upg_v.add_child(dlbl)

		var upg_txt: String = "已满级" if next_wp < 0 else "消耗 %d WP 升级\n(Lv.%d → %d)" % [next_wp, sel_lv, sel_lv + 1]
		var can_upg: bool = (next_wp >= 0 and wp_avail >= next_wp)
		var upg_btn: Button = _make_action_button(upg_txt, can_upg, Vector2(144.0, 44.0), 13)
		upg_btn.disabled = not can_upg
		var cap_said: String = sel_art_id
		var cap_sname: String = str(sel_eff.get("name_zh", sel_art_id))
		upg_btn.pressed.connect(func() -> void:
			var ures: Dictionary = _rpg.upgrade_art(hid, cap_said)
			if bool(ures.get("ok", false)):
				_set_feedback("%s 战技【%s】升至 Lv.%d！" % [str(hero_stats.get("name_zh", hid)), cap_sname, int(ures.get("new_level", sel_lv + 1))], true)
			else:
				_set_feedback("升级失败：%s" % _translate_reason(str(ures.get("reason", ""))), false)
			_rebuild_current_tab()
		)
		upg_h.add_child(upg_btn)

	# All 6 Unlockable Arts for swapping
	var hero_db_cfg: Dictionary = (_rpg.get_database().get("heroes", {}) as Dictionary).get(hid, {}) as Dictionary
	var unlockable_list: Array = hero_db_cfg.get("unlockable_arts", []) as Array
	var swap_target_label: String = "槽位 %d" % (_selected_art_slot + 1) if _selected_art_slot < 4 else "请先点选左侧 1~4 号出战槽"
	art_insp_v.add_child(_make_label("可替换战技库（当前目标：%s）" % swap_target_label, 14, COL_INK_SEC, true, false))

	var arts_grid: GridContainer = GridContainer.new()
	arts_grid.columns = 2
	arts_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arts_grid.add_theme_constant_override("h_separation", 8)
	arts_grid.add_theme_constant_override("v_separation", 6)
	art_insp_v.add_child(arts_grid)

	for ua_v: Variant in unlockable_list:
		var uaid: String = str(ua_v)
		var ueff: Dictionary = _rpg.get_art_effective_data(hid, uaid)
		var is_unl: bool = unlocked_arts.has(uaid)
		var eq_slot_i: int = active_slots.find(uaid)
		var req_lv: int = int(ueff.get("unlock_level", 1))

		var ucard: PanelContainer = PanelContainer.new()
		ucard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ucard.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG if eq_slot_i >= 0 else COL_CARD_BG, COL_BORDER_GOLD if eq_slot_i >= 0 else COL_BORDER_SKY, 1, 8, 8, 6))
		arts_grid.add_child(ucard)

		var uh: HBoxContainer = HBoxContainer.new()
		uh.add_theme_constant_override("separation", 8)
		ucard.add_child(uh)

		var uic: TextureRect = _make_icon_rect(_resolve_art_icon(ueff), 36)
		if not is_unl:
			uic.modulate = Color(1.0, 1.0, 1.0, 0.40)
		uh.add_child(uic)

		var uv: VBoxContainer = VBoxContainer.new()
		uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		uv.add_theme_constant_override("separation", 1)
		uh.add_child(uv)
		uv.add_child(_make_label("%s  Lv.%d" % [str(ueff.get("name_zh", uaid)), int(ueff.get("level", 1))], 13, COL_INK if is_unl else COL_MUTED, true, false))
		var meta_s: String = _format_art_tags(ueff) if is_unl else ("Lv.%d 解锁" % req_lv)
		uv.add_child(_make_label(meta_s, 11, COL_ACCENT_SKY if is_unl else COL_MUTED, false, false))

		var btxt: String = ("槽%d中" % (eq_slot_i + 1)) if eq_slot_i >= 0 else ("装配" if is_unl else "未解锁")
		var can_swap: bool = is_unl and _selected_art_slot < 4 and eq_slot_i != _selected_art_slot
		var sbtn: Button = _make_action_button(btxt, can_swap, Vector2(68.0, 30.0), 12)
		sbtn.disabled = not can_swap
		var cap_uaid: String = uaid
		var cap_uaname: String = str(ueff.get("name_zh", uaid))
		sbtn.pressed.connect(func() -> void:
			if _rpg.equip_art(hid, _selected_art_slot, cap_uaid):
				_set_feedback("已将【%s】装配至槽位 %d" % [cap_uaname, _selected_art_slot + 1], true)
				_rebuild_current_tab()
		)
		uh.add_child(sbtn)

	# Bottom Section: 3-Branch x 3-Tier Passive Skill Tree
	var tree_panel: PanelContainer = PanelContainer.new()
	tree_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 14, 12))
	tree_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_v.add_child(tree_panel)

	var tree_v: VBoxContainer = VBoxContainer.new()
	tree_v.add_theme_constant_override("separation", 10)
	tree_panel.add_child(tree_v)
	tree_v.add_child(_make_label("三系被动天赋树（每系 3 阶，消耗 SP 按阶依次解锁）", 16, COL_INK, true, false))

	var branches: Array[Dictionary] = _rpg.get_hero_passive_branches(hid)
	for br: Dictionary in branches:
		var br_row: PanelContainer = PanelContainer.new()
		br_row.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 10, 10, 8))
		br_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tree_v.add_child(br_row)

		var bh: HBoxContainer = HBoxContainer.new()
		bh.add_theme_constant_override("separation", 8)
		br_row.add_child(bh)

		var br_title_box: PanelContainer = PanelContainer.new()
		br_title_box.custom_minimum_size = Vector2(138.0, 0.0)
		br_title_box.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 8, 8, 8))
		bh.add_child(br_title_box)
		var b_lbl: Label = _make_label(str(br.get("name_zh", "")), 15, COL_INK, true, false)
		b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		br_title_box.add_child(b_lbl)

		var nodes: Array = br.get("nodes", []) as Array
		for n_idx: int in range(nodes.size()):
			if n_idx > 0:
				var arrow: Label = _make_label("→", 20, COL_ACCENT_GOLD, true, false)
				arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				bh.add_child(arrow)

			var nd: Dictionary = nodes[n_idx] as Dictionary
			var nid: String = str(nd.get("id", ""))
			var tier: int = int(nd.get("tier", n_idx + 1))
			var sp_cost: int = int(nd.get("sp_cost", 1))
			var is_mastered: bool = unlocked_passives.has(nid)
			var prereq_ok: bool = (tier <= 1) or (n_idx > 0 and unlocked_passives.has(str((nodes[n_idx - 1] as Dictionary).get("id", ""))))
			var can_unlock: bool = (not is_mastered) and prereq_ok and (sp_avail >= sp_cost)

			var n_bg: Color = Color(0.90, 0.98, 0.93, 0.98) if is_mastered else (COL_CARD_BG if can_unlock else Color(0.92, 0.95, 0.97, 0.85))
			var n_bd: Color = COL_HP_GREEN if is_mastered else (COL_ACCENT_SKY if can_unlock else COL_BORDER_SKY)
			var ncard: PanelContainer = PanelContainer.new()
			ncard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ncard.add_theme_stylebox_override("panel", _make_panel_box(n_bg, n_bd, 2 if (is_mastered or can_unlock) else 1, 10, 10, 8))
			bh.add_child(ncard)

			var nv: VBoxContainer = VBoxContainer.new()
			nv.add_theme_constant_override("separation", 3)
			ncard.add_child(nv)

			var ntop: HBoxContainer = HBoxContainer.new()
			ntop.add_theme_constant_override("separation", 6)
			nv.add_child(ntop)
			var n_title: Label = _make_label("T%d · %s" % [tier, str(nd.get("name_zh", nid))], 14, COL_INK, true, false)
			n_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ntop.add_child(n_title)

			var state_txt: String = "已掌握" if is_mastered else ("解锁 %dSP" % sp_cost if prereq_ok else "需前置")
			var state_col: Color = COL_POS_GREEN if is_mastered else (COL_ACCENT_SKY if can_unlock else COL_MUTED)
			ntop.add_child(_make_label(state_txt, 12, state_col, true, false))

			var ndesc: Label = _make_label(str(nd.get("desc_zh", "")), 12, COL_INK_SEC, false, false)
			ndesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nv.add_child(ndesc)

			if not is_mastered:
				var ubtn: Button = _make_action_button("消耗 %d SP 解锁" % sp_cost if can_unlock else ("SP不足 (需%d)" % sp_cost if prereq_ok else "前置未解锁"), can_unlock, Vector2(0.0, 28.0), 12)
				ubtn.disabled = not can_unlock
				var cap_nid: String = nid
				var cap_nnm: String = str(nd.get("name_zh", nid))
				ubtn.pressed.connect(func() -> void:
					var pres: Dictionary = _rpg.unlock_passive_node(hid, cap_nid)
					if bool(pres.get("ok", false)):
						_set_feedback("已点亮被动天赋【%s】！" % cap_nnm, true)
					else:
						_set_feedback("无法点亮：%s" % _translate_reason(str(pres.get("reason", ""))), false)
					_rebuild_current_tab()
				)
				nv.add_child(ubtn)


func _build_art_slot_card(slot_label: String, eff: Dictionary, selected: bool, is_talent: bool) -> PanelContainer:
	var bg: Color = Color(1.0, 0.985, 0.945, 0.98) if is_talent else COL_SUBCARD_BG
	var bd: Color = COL_BORDER_GOLD if (selected or is_talent) else COL_BORDER_SKY
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_panel_box(bg, bd, 2 if selected else 1, 10, 10, 8))

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	row.add_child(_make_icon_rect(_resolve_art_icon(eff), 46))

	var iv: VBoxContainer = VBoxContainer.new()
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	iv.add_theme_constant_override("separation", 2)
	row.add_child(iv)

	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 6)
	iv.add_child(top)
	top.add_child(_make_label(slot_label, 12, COL_GOLD_TEXT if is_talent else COL_MUTED, true, false))
	var lv_lbl: Label = _make_label("Lv.%d" % int(eff.get("level", 1)), 12, COL_ACCENT_SKY, true, true)
	lv_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(lv_lbl)

	iv.add_child(_make_label(str(eff.get("name_zh", "未装配")), 15, COL_INK, true, false))
	iv.add_child(_make_label(_format_art_tags(eff), 12, COL_INK_SEC, false, false))
	return card


# ============================================================================
# Tab 4: 5-Category Items, Quickbar (F1-F4) & 3-Slot Flavor Pouch (`items`)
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
		var btn: Button = _make_action_button("%s (%d)" % [str(c_def["label"]), cnt_items], cid == _selected_item_cat, Vector2(180.0, 38.0), 14)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_cid: String = cid
		btn.pressed.connect(func() -> void:
			_selected_item_cat = cap_cid
			_selected_item_id = ""
			_rebuild_current_tab()
		)
		cat_h.add_child(btn)

	# Body Split: Left Items Grid | Right Use + Quickbar + Pouch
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
		var empty_l: Label = _make_label("该分类当前没有道具，可探索宝箱、战胜郊外魔物或前往星露道具馆购入。", 15, COL_MUTED, false, false)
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

			var cap_iid: String = iid
			icard.add_child(_make_overlay_click_button(func() -> void:
				_selected_item_id = cap_iid
				_rebuild_current_tab()
			))

	# Right Column: Selected Item Action + 4 Quickbar + 3 Pouch Slots
	var right_scroll: ScrollContainer = _make_scroll_container()
	right_scroll.custom_minimum_size = Vector2(540.0, 0.0)
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_child(right_scroll)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 10)
	right_scroll.add_child(right_v)

	# Selected Item Use Card
	var sel_card: PanelContainer = PanelContainer.new()
	sel_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_GOLD, 1, 12, 12, 10))
	right_v.add_child(sel_card)

	var sel_v: VBoxContainer = VBoxContainer.new()
	sel_v.add_theme_constant_override("separation", 8)
	sel_card.add_child(sel_v)

	if _selected_item_id != "":
		var idef: Dictionary = _rpg.get_item_def(_selected_item_id)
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

		var cat_s: String = str(idef.get("category", ""))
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
	else:
		sel_v.add_child(_make_label("请选择左侧道具查看详情、使用或配置到快捷栏", 14, COL_MUTED, false, false))

	# 4-Slot Quickbar (F1-F4)
	var qb_card: PanelContainer = PanelContainer.new()
	qb_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 12, 10))
	right_v.add_child(qb_card)

	var qb_v: VBoxContainer = VBoxContainer.new()
	qb_v.add_theme_constant_override("separation", 6)
	qb_card.add_child(qb_v)
	qb_v.add_child(_make_label("快捷栏配置 [F1 – F4 / 战斗 5–8]", 15, COL_INK, true, false))

	var quick_arr: Array[String] = _rpg.get_quick_items()
	var can_assign_quick: bool = false
	if _selected_item_id != "":
		var q_def: Dictionary = _rpg.get_item_def(_selected_item_id)
		var q_cat: String = str(q_def.get("category", ""))
		can_assign_quick = (q_cat == "consumable" or q_cat == "tactical") and bool(q_def.get("usable_in_combat", false))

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

		var set_btn: Button = _make_action_button("设为选中", can_assign_quick, Vector2(88.0, 30.0), 12)
		set_btn.disabled = not can_assign_quick
		var cap_qidx: int = q_idx
		set_btn.pressed.connect(func() -> void:
			if _rpg.set_quick_item(cap_qidx, _selected_item_id):
				_set_feedback("已将【%s】绑定至快捷槽 F%d" % [str(_rpg.get_item_def(_selected_item_id).get("name_zh", _selected_item_id)), cap_qidx + 1], true)
				_rebuild_current_tab()
		)
		qh.add_child(set_btn)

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


# ============================================================================
# Tab 5: Party Formation & Atomic Save/Load (`party_save`)
# ============================================================================

func _build_tab_party_save() -> void:
	var body_h: HBoxContainer = HBoxContainer.new()
	body_h.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_h.add_theme_constant_override("separation", 14)
	_body_host.add_child(body_h)

	# Left: 4-Hero Roster Manager
	var party_panel: PanelContainer = PanelContainer.new()
	party_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 14, 14, 12))
	body_h.add_child(party_panel)

	var party_scroll: ScrollContainer = _make_scroll_container()
	party_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_panel.add_child(party_scroll)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 10)
	party_scroll.add_child(pv)

	pv.add_child(_make_label("出战编队与领队调度（实时同步 3D 场景小队）", 18, COL_INK, true, false))

	var squad: Array[String] = _rpg.get_active_squad()
	var reserve: Array[String] = _rpg.get_reserve_heroes()
	var leader_id: String = _rpg.get_leader_id()
	var reserve_first: String = reserve[0] if not reserve.is_empty() else ""

	for s_idx: int in range(squad.size()):
		var hid: String = squad[s_idx]
		var st: Dictionary = _rpg.get_hero_stats(hid)
		var is_lead: bool = (hid == leader_id)

		var scard: PanelContainer = PanelContainer.new()
		scard.add_theme_stylebox_override("panel", _make_panel_box(Color(1.0, 0.99, 0.94, 0.98) if is_lead else COL_SUBCARD_BG, COL_BORDER_GOLD if is_lead else COL_BORDER_SKY, 2 if is_lead else 1, 10, 12, 10))
		scard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_child(scard)

		var sh: HBoxContainer = HBoxContainer.new()
		sh.add_theme_constant_override("separation", 12)
		scard.add_child(sh)

		sh.add_child(_make_icon_rect(_resolve_portrait(hid), 64))

		var sv: VBoxContainer = VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_constant_override("separation", 3)
		sh.add_child(sv)

		var sh_top: HBoxContainer = HBoxContainer.new()
		sh_top.add_theme_constant_override("separation", 8)
		sv.add_child(sh_top)
		sh_top.add_child(_make_pill_badge("出战 %d 号位" % (s_idx + 1), COL_SKY_STRIP, COL_ACCENT_SKY))
		sh_top.add_child(_make_icon_rect(_resolve_role_icon(str(st.get("role", "attacker"))), 20))
		sh_top.add_child(_make_label(str(st.get("name_zh", hid)), 17, COL_INK, true, false))
		sh_top.add_child(_make_label("Lv.%d" % int(st.get("level", 1)), 15, COL_ACCENT_SKY, true, true))
		if is_lead:
			sh_top.add_child(_make_pill_badge("当前领队", Color(0.99, 0.93, 0.78, 1.0), COL_GOLD_TEXT))

		sv.add_child(_make_label("HP %d/%d  |  攻击 %d  |  以太 %d  |  防御 %d  |  敏捷 %d" % [
			int(st.get("hp", 0)), int(st.get("max_hp", 1)),
			int(st.get("atk", 0)), int(st.get("mag", 0)),
			int(st.get("def", 0)), int(st.get("agi", 0)),
		], 13, COL_INK_SEC, false, false))

		var btn_col: VBoxContainer = VBoxContainer.new()
		btn_col.add_theme_constant_override("separation", 5)
		sh.add_child(btn_col)

		var lead_btn: Button = _make_action_button("领队中" if is_lead else "设为领队", not is_lead, Vector2(118.0, 32.0), 13)
		lead_btn.disabled = is_lead
		var cap_lhid: String = hid
		var cap_lname: String = str(st.get("name_zh", hid))
		lead_btn.pressed.connect(func() -> void:
			if _rpg.set_leader(cap_lhid):
				squad_changed.emit()
				_set_feedback("已将 %s 设为探索与战斗领队！" % cap_lname, true)
				_rebuild_current_tab()
		)
		btn_col.add_child(lead_btn)

		if reserve_first != "":
			var rname: String = str(_rpg.get_hero_stats(reserve_first).get("name_zh", reserve_first))
			var swap_btn: Button = _make_action_button("换入 %s" % rname, true, Vector2(118.0, 32.0), 12)
			var cap_sidx: int = s_idx
			var cap_rfirst: String = reserve_first
			swap_btn.pressed.connect(func() -> void:
				if _rpg.swap_squad_member(cap_sidx, cap_rfirst):
					squad_changed.emit()
					_set_feedback("已将 %s 调入出战小队 %d 号位！" % [rname, cap_sidx + 1], true)
					_rebuild_current_tab()
			)
			btn_col.add_child(swap_btn)

	pv.add_child(_make_label("后备席同伴（可随时一键轮换入队）", 16, COL_INK_SEC, true, false))
	for rid: String in reserve:
		var rst: Dictionary = _rpg.get_hero_stats(rid)
		var rcard: PanelContainer = PanelContainer.new()
		rcard.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 10, 12, 10))
		rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_child(rcard)

		var rh: HBoxContainer = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 12)
		rcard.add_child(rh)
		rh.add_child(_make_icon_rect(_resolve_portrait(rid), 58))

		var rv: VBoxContainer = VBoxContainer.new()
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.add_theme_constant_override("separation", 4)
		rh.add_child(rv)
		rv.add_child(_make_label("%s  (%s)  Lv.%d" % [str(rst.get("name_zh", rid)), str(rst.get("role_zh", "")), int(rst.get("level", 1))], 16, COL_INK, true, false))
		rv.add_child(_make_label("HP %d/%d  |  攻击 %d  |  以太 %d  |  敏捷 %d" % [
			int(rst.get("hp", 0)), int(rst.get("max_hp", 1)),
			int(rst.get("atk", 0)), int(rst.get("mag", 0)), int(rst.get("agi", 0)),
		], 13, COL_MUTED, false, false))

		var swap_h: HBoxContainer = HBoxContainer.new()
		swap_h.add_theme_constant_override("separation", 6)
		rv.add_child(swap_h)
		for target_idx: int in range(squad.size()):
			var sb: Button = _make_action_button("替换%d号位" % (target_idx + 1), true, Vector2(96.0, 30.0), 12)
			var cap_ti: int = target_idx
			var cap_rid: String = rid
			var cap_rnm: String = str(rst.get("name_zh", rid))
			sb.pressed.connect(func() -> void:
				if _rpg.swap_squad_member(cap_ti, cap_rid):
					squad_changed.emit()
					_set_feedback("已将 %s 调入出战 %d 号位！" % [cap_rnm, cap_ti + 1], true)
					_rebuild_current_tab()
			)
			swap_h.add_child(sb)

	# Right: Atomic Save / Load Slots
	var save_panel: PanelContainer = PanelContainer.new()
	save_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	save_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 14, 14, 12))
	body_h.add_child(save_panel)

	var save_scroll: ScrollContainer = _make_scroll_container()
	save_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	save_panel.add_child(save_scroll)

	var sv_root: VBoxContainer = VBoxContainer.new()
	sv_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv_root.add_theme_constant_override("separation", 10)
	save_scroll.add_child(sv_root)

	sv_root.add_child(_make_label("冒险档案管理（原子写入 · 双重备份防损坏）", 18, COL_INK, true, false))

	for slot_cfg: Dictionary in SAVE_SLOTS:
		var spath: String = str(slot_cfg["path"])
		var is_manual: bool = bool(slot_cfg["manual"])
		var meta: Dictionary = _peek_save_metadata(spath)
		var has_save: bool = not meta.is_empty()

		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG if has_save else COL_CARD_BG, COL_BORDER_GOLD if has_save else COL_BORDER_SKY, 1, 10, 12, 10))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv_root.add_child(card)

		var ch: HBoxContainer = HBoxContainer.new()
		ch.add_theme_constant_override("separation", 10)
		card.add_child(ch)

		var lead_hid_meta: String = str(meta.get("leader_id", _rpg.get_leader_id()))
		var icon_tex: Texture2D = _resolve_portrait(lead_hid_meta) if has_save else _resolve_icon("ui_windbell")
		var ic_r: TextureRect = _make_icon_rect(icon_tex, 52)
		if not has_save:
			ic_r.modulate = Color(1.0, 1.0, 1.0, 0.45)
		ch.add_child(ic_r)

		var mv: VBoxContainer = VBoxContainer.new()
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mv.add_theme_constant_override("separation", 3)
		ch.add_child(mv)

		mv.add_child(_make_label(str(slot_cfg["label"]) + ("  [已存档]" if has_save else "  [空槽位]"), 16, COL_INK, true, false))
		if has_save:
			mv.add_child(_make_label("领队 %s Lv.%d  |  金币 %dG  |  %s" % [
				str(meta.get("leader_name_zh", lead_hid_meta)),
				int(meta.get("leader_level", 1)),
				int(meta.get("gold", 0)),
				str(meta.get("time_str", "")),
			], 13, COL_INK_SEC, false, false))
		else:
			mv.add_child(_make_label("尚未写入档案，可点击右侧按钮保存当前冒险进度", 13, COL_MUTED, false, false))

		var b_row: HBoxContainer = HBoxContainer.new()
		b_row.add_theme_constant_override("separation", 6)
		ch.add_child(b_row)

		if is_manual:
			var save_btn: Button = _make_action_button("覆盖保存" if has_save else "保存进度", true, Vector2(98.0, 36.0), 13)
			var cap_spath: String = spath
			var cap_slbl: String = str(slot_cfg["label"])
			save_btn.pressed.connect(func() -> void:
				var err: Error = _rpg.save_atomic(cap_spath)
				if err == OK:
					_set_feedback("已成功原子写入【%s】！" % cap_slbl, true)
				else:
					_set_feedback("保存失败（错误码 %d）" % int(err), false)
				_rebuild_current_tab()
			)
			b_row.add_child(save_btn)

		var load_btn: Button = _make_action_button("读取档案", has_save, Vector2(96.0, 36.0), 13)
		load_btn.disabled = not has_save
		var cap_lpath: String = spath
		var cap_llbl: String = str(slot_cfg["label"])
		load_btn.pressed.connect(func() -> void:
			var lres: Dictionary = _rpg.load_save(cap_lpath)
			if bool(lres.get("ok", false)):
				squad_changed.emit()
				save_loaded.emit()
				_set_feedback("已读取【%s】，角色与世界状态同步完成！" % cap_llbl, true)
				_rebuild_current_tab()
			else:
				_set_feedback("读取【%s】失败或档案已损坏" % cap_llbl, false)
		)
		b_row.add_child(load_btn)


# ============================================================================
# Formatting, Icon Resolution & UI Factory Helpers
# ============================================================================

func _resolve_icon(icon_key: String) -> Texture2D:
	if _ui_theme != null:
		return _ui_theme.get_icon(icon_key)
	return null


func _resolve_portrait(hid: String) -> Texture2D:
	if _ui_theme != null:
		return _ui_theme.resolve_portrait(hid)
	return null


func _resolve_role_icon(role: String) -> Texture2D:
	if _ui_theme != null:
		return _ui_theme.resolve_role_icon(role)
	return null


func _resolve_item_icon(idef: Dictionary) -> Texture2D:
	if _ui_theme != null:
		return _ui_theme.resolve_item_icon(idef)
	return null


func _resolve_art_icon(adef: Dictionary) -> Texture2D:
	if _ui_theme != null:
		return _ui_theme.resolve_art_icon(adef)
	return null


func _resolve_slot_equipment_icon(slot_id: String, eq_def: Dictionary) -> Texture2D:
	if _ui_theme == null:
		return null
	if not eq_def.is_empty():
		var t: Texture2D = _ui_theme.resolve_equipment_icon(eq_def)
		if t != null:
			return t
	var t_slot: Texture2D = _ui_theme.resolve_equipment_icon({"slot": slot_id, "id": ""})
	if t_slot != null:
		return t_slot
	return _ui_theme.get_icon("ui_windbell")


func _resolve_slot_gem_icon(gem_def: Dictionary) -> Texture2D:
	if _ui_theme == null:
		return null
	if not gem_def.is_empty():
		var t: Texture2D = _ui_theme.resolve_gem_icon(gem_def)
		if t != null:
			return t
	var fallback: Texture2D = _ui_theme.get_icon("gem_pearl")
	return fallback if fallback != null else _ui_theme.get_icon("ui_windbell")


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


func _format_stat_value(skey: String, val: float) -> String:
	if skey == "crit":
		return "%.1f%%" % (val * 100.0 if val < 1.0 else val)
	return str(roundi(val))


func _format_eq_summary(eq_def: Dictionary, enh_lv: int) -> String:
	var parts: Array[String] = []
	var enh_per: Dictionary = eq_def.get("enhance_per_level", {}) as Dictionary
	var stat_names: Dictionary = {"max_hp": "生命", "atk": "攻击", "mag": "以太", "def": "防御", "agi": "敏捷", "crit": "暴击"}
	for m_v: Variant in (eq_def.get("mods", []) as Array):
		var m: Dictionary = m_v as Dictionary
		var sk: String = str(m.get("stat", ""))
		var sn: String = str(stat_names.get(sk, sk))
		var v: float = float(m.get("value", 0.0))
		if enh_lv > 0 and enh_per.has(sk):
			v += float(enh_per[sk]) * float(enh_lv)
		if str(m.get("kind", "flat")) == "pct" or sk == "crit":
			parts.append("%s +%d%%" % [sn, roundi(v * 100.0 if absf(v) < 1.5 else v)])
		else:
			parts.append("%s +%d" % [sn, roundi(v)])
	return "  ".join(parts) if not parts.is_empty() else str(eq_def.get("desc_zh", ""))


func _format_mods_list(mods: Array) -> String:
	var stat_names: Dictionary = {"max_hp": "生命", "atk": "攻击", "mag": "以太", "def": "防御", "agi": "敏捷", "crit": "暴击"}
	var parts: Array[String] = []
	for m_v: Variant in mods:
		var m: Dictionary = m_v as Dictionary
		var sk: String = str(m.get("stat", ""))
		var sn: String = str(stat_names.get(sk, sk))
		var v: float = float(m.get("value", 0.0))
		if str(m.get("kind", "flat")) == "pct" or sk == "crit":
			parts.append("%s +%d%%" % [sn, roundi(v * 100.0)])
		else:
			parts.append("%s +%d" % [sn, roundi(v)])
	return "  ".join(parts)


func _format_combat_effects(ce: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var pct_labels: Dictionary = {
		"cancel_dmg": "风鸣接技伤害",
		"cancel_bonus": "风鸣接技伤害",
		"back_crit": "背击暴击率",
		"flank_dmg": "侧击伤害",
		"break_rate": "破衡效率",
		"lifesteal": "攻击吸血",
		"heal_boost": "治疗加成",
		"dodge_cd_reduce": "闪避冷却缩短",
		"dmg_taken_reduce": "所受伤害减免",
		"gale_shatter_dmg": "暴风终结伤害",
	}
	var flat_labels: Dictionary = {
		"start_concert": "开局协奏充能",
		"regen_per_sec": "每秒生命回复",
	}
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
			if fval <= 1.0:
				out.append("仇恨倍率 +%d%%" % roundi(fval * 100.0))
			else:
				out.append("仇恨倍率 x%.2f" % fval)
		else:
			out.append("%s +%.0f%%" % [k, fval * 100.0] if absf(fval) <= 1.0 else "%s +%d" % [k, roundi(fval)])
	return out


func _format_art_tags(adef: Dictionary) -> String:
	var elem_zh: Dictionary = {"phys": "物理", "wind": "疾风", "flame": "烈焰", "holy": "圣光", "earth": "大地"}
	var combo_zh: Dictionary = {"break": "破衡", "topple": "倾覆", "gale_shatter": "暴风终结"}
	var pos_zh: Dictionary = {"flank": "侧击加成", "rear": "背击加成", "front": "正面迎敌"}
	var parts: Array[String] = []
	parts.append(str(elem_zh.get(str(adef.get("element", "phys")), "物理")))
	var cm: String = str(adef.get("combo_apply", ""))
	if combo_zh.has(cm):
		parts.append(str(combo_zh[cm]))
	var ps: String = str(adef.get("positional", "any"))
	if pos_zh.has(ps):
		parts.append(str(pos_zh[ps]))
	parts.append("威力x%.2f" % float(adef.get("power_mult", 1.0)))
	parts.append("CD %.1fs" % float(adef.get("cd_sec", 6.0)))
	return " · ".join(parts)


func _find_who_wears_equipment(eq_id: String, exclude_hid: String, exclude_slot: String) -> String:
	for hid: String in _rpg.get_hero_order():
		var eq_map: Dictionary = _rpg.get_equipped_map(hid)
		for s_v: Variant in eq_map.keys():
			var s_str: String = str(s_v)
			if hid == exclude_hid and s_str == exclude_slot:
				continue
			if str(eq_map[s_v]) == eq_id:
				return str(_rpg.get_hero_stats(hid).get("name_zh", hid))
	return ""


func _count_total_equipped_elsewhere(eq_id: String, exclude_hid: String, exclude_slot: String) -> int:
	var used: int = 0
	for hid: String in _rpg.get_hero_order():
		var eq_map: Dictionary = _rpg.get_equipped_map(hid)
		for s_v: Variant in eq_map.keys():
			var s_str: String = str(s_v)
			if hid == exclude_hid and s_str == exclude_slot:
				continue
			if str(eq_map[s_v]) == eq_id:
				used += 1
	return used


func _count_socketed_gems_elsewhere(gem_id: String, exclude_hid: String, exclude_slot: int) -> int:
	var used: int = 0
	for hid: String in _rpg.get_hero_order():
		var rec: Dictionary = _rpg.get_hero_record(hid)
		var gems: Array = rec.get("gems", []) as Array
		for idx: int in range(mini(2, gems.size())):
			if hid == exclude_hid and idx == exclude_slot:
				continue
			if str(gems[idx]) == gem_id:
				used += 1
	return used


func _translate_reason(reason: String) -> String:
	match reason:
		"level_too_low":
			return "角色等级未达到穿戴要求"
		"all_copies_equipped":
			return "该装备或晶石已全部被其他同伴穿戴"
		"no_available_gem":
			return "没有空闲的同款音律晶石"
		"insufficient_wp":
			return "武技点 WP 不足"
		"insufficient_sp":
			return "天赋点 SP 不足"
		"prerequisite_locked":
			return "请先解锁上一阶天赋节点"
		"target_ko":
			return "目标处于重伤状态，需使用苏生类道具"
		_:
			return reason if reason != "" else "条件未满足"


func _peek_save_metadata(path: String) -> Dictionary:
	var cand_paths: Array[String] = [path, path + ".bak"]
	for p: String in cand_paths:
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
		var heroes_d: Dictionary = data.get("heroes", {}) as Dictionary
		var lead_d: Dictionary = heroes_d.get(lead_id, {}) as Dictionary
		var lead_lv: int = int(lead_d.get("level", 1))
		var unix_t: int = int(data.get("saved_at_unix", 0))
		var dt_dict: Dictionary = Time.get_datetime_dict_from_unix_time(unix_t) if unix_t > 0 else {}
		var time_str: String = "%04d-%02d-%02d %02d:%02d" % [
			int(dt_dict.get("year", 2026)),
			int(dt_dict.get("month", 1)),
			int(dt_dict.get("day", 1)),
			int(dt_dict.get("hour", 0)),
			int(dt_dict.get("minute", 0)),
		] if not dt_dict.is_empty() else "本地档案"
		var lead_name: String = str((_rpg.get_database().get("heroes", {}) as Dictionary).get(lead_id, {}).get("name_zh", lead_id))
		return {
			"leader_id": lead_id,
			"leader_name_zh": lead_name,
			"leader_level": lead_lv,
			"gold": int(data.get("gold", 0)),
			"time_str": time_str,
		}
	return {}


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
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _make_panel_box(bg, text_col.lerp(COL_BORDER_SKY, 0.4), 1, 9, 9, 3))
	pill.add_child(_make_label(txt, 12, text_col, true, false))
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
	_style_button(btn, primary)
	return btn


func _style_button(btn: Button, primary: bool) -> void:
	if _ui_theme != null:
		btn.add_theme_stylebox_override("normal", _ui_theme.make_button_style(primary, false, false))
		btn.add_theme_stylebox_override("hover", _ui_theme.make_button_style(primary, true, false))
		btn.add_theme_stylebox_override("pressed", _ui_theme.make_button_style(primary, false, true))
	else:
		var norm_bg: Color = COL_ACCENT_SKY if primary else COL_CARD_BG
		var hov_bg: Color = Color(0.20, 0.58, 0.80, 1.0) if primary else COL_SKY_STRIP
		var prs_bg: Color = Color(0.12, 0.44, 0.65, 1.0) if primary else COL_SUBCARD_BG
		var bd: Color = COL_BORDER_GOLD if primary else COL_BORDER_SKY
		btn.add_theme_stylebox_override("normal", _make_panel_box(norm_bg, bd, 1, 9, 10, 6))
		btn.add_theme_stylebox_override("hover", _make_panel_box(hov_bg, COL_BORDER_GOLD, 1, 9, 10, 6))
		btn.add_theme_stylebox_override("pressed", _make_panel_box(prs_bg, COL_BORDER_GOLD, 1, 9, 10, 6))
	var dis_sb: StyleBoxFlat = _make_panel_box(Color(0.88, 0.92, 0.95, 0.65), Color(0.70, 0.78, 0.85, 0.70), 1, 9, 10, 6)
	btn.add_theme_stylebox_override("disabled", dis_sb)
	btn.add_theme_color_override("font_color", Color.WHITE if primary else COL_INK)
	btn.add_theme_color_override("font_hover_color", Color.WHITE if primary else COL_INK)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE if primary else COL_INK)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)


func _make_overlay_click_button(on_press: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = ""
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var empty_sb: StyleBoxFlat = StyleBoxFlat.new()
	empty_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	empty_sb.set_corner_radius_all(10)
	var hov_sb: StyleBoxFlat = StyleBoxFlat.new()
	hov_sb.bg_color = Color(0.15, 0.52, 0.74, 0.08)
	hov_sb.border_color = COL_BORDER_GOLD
	hov_sb.set_border_width_all(1)
	hov_sb.set_corner_radius_all(10)
	btn.add_theme_stylebox_override("normal", empty_sb)
	btn.add_theme_stylebox_override("hover", hov_sb)
	btn.add_theme_stylebox_override("pressed", hov_sb)
	btn.add_theme_stylebox_override("focus", empty_sb)
	btn.pressed.connect(on_press)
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
