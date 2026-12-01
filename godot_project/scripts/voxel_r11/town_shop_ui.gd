extends CanvasLayer
class_name TownShopUI

## Warm parchment town RPG interaction UI layer for Morningwind Hamlet (Round 18).
## Provides:
##   1. Top-right compact Gold & Aren HP/MP status mini-bar (staggered safely left of Minimap & Audio button)
##   2. Interior floor stack pill (B1 / 1F / 2F / 3F)
##   3. Centered Windbell Parchment interactive modal for:
##      weapon_shop, item_shop, alchemy_synth, inn_service, guild_bounties, cathedral_blessing, bag_equip
##   4. Bottom-right golden parchment toast & clean QA click hooks

signal menu_opened(service_type: String)
signal menu_closed
signal action_completed(action_kind: String, result: Dictionary)

const THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const FONT_REG_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_MED_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"

const KIT_DIR := "res://assets/ui_round5/kit/"

const SERVICE_META := {
	"weapon_shop": {
		"title": "晨风铁匠锻造铺 · 武器与防具",
		"subtitle": "挑选趁手的武器与护甲，购买后将自动为对应同伴穿戴生效",
	},
	"item_shop": {
		"title": "晨风杂货补给铺 · 回复与补给道具",
		"subtitle": "冒险出发前务必备足草药、魔力以太与蜂蜜烤面包",
	},
	"alchemy_synth": {
		"title": "星辉炼金工坊 · 药剂调和台",
		"subtitle": "消耗基础草药与魔力以太，合成高阶回复圣露",
	},
	"inn_service": {
		"title": "晨风酒馆与旅馆 · 食宿休整",
		"subtitle": "只需 30G 即可享用热腾腾的晚餐与软床，全队恢复满生命与魔力",
	},
	"guild_bounties": {
		"title": "冒险者公会总部 · 委托公告板",
		"subtitle": "接取晨风探索与补给委托，达成条件后在此一键领取赏金",
	},
	"cathedral_blessing": {
		"title": "晨风大圣堂 · 光之祈福祭坛",
		"subtitle": "风铃圣光免费庇护每一位旅人，祈福即可恢复全队生命与魔力",
	},
	"bag_equip": {
		"title": "冒险行囊 · 装备穿戴与道具使用",
		"subtitle": "查看全队实时攻防属性，切换已拥有装备或使用补给道具",
	},
}

const COL_INK := Color("#2A1E1B")
const COL_BRONZE := Color("#5E3415")
const COL_MUTED := Color("#6E553D")
const COL_GOLD_TEXT := Color("#8C5312")
const COL_OK := Color("#246B3B")
const COL_WARN := Color("#9E3426")
const COL_CARD_BG := Color("#EFE1C2")
const COL_CARD_BORDER := Color("#9B784E")
const COL_CARD_HIGHLIGHT := Color("#E9B85C")

const HUD_SUB_LAYER_INDEX := 9

var _hud_sub_layer: CanvasLayer = null
var _hud_sub_root: Control = null
var _root: Control = null
var _ui_scale: float = 1.25
var _hud_visible: bool = true
var _shortcuts_enabled: bool = true

# Top-right compact gold & party mini-bar
var _mini_panel: PanelContainer = null
var _mini_vbox: VBoxContainer = null
var _mini_gold_lbl: Label = null
var _mini_aren_lbl: Label = null
var _mini_bounty_lbl: Label = null
var _mini_bag_btn: Button = null

# Interior floor stack pill
var _floor_pill_panel: PanelContainer = null
var _floor_pill_hbox: HBoxContainer = null
var _floor_labels: Array[String] = []
var _floor_chips: Array[Dictionary] = [] # [{panel: PanelContainer, label: Label}]
var _floor_chip_active_sb: StyleBoxFlat = null
var _floor_chip_inactive_sb: StyleBoxFlat = null
var _floor_active_idx: int = 0
var _floor_visible: bool = false

# Cached overlay refs for automatic dialogue/CG HUD suppression (zero per-frame tree scan)
var _cached_speech_bubble: Control = null
var _cached_dialogue_runner: Node = null
var _cached_event_cg: Node = null
var _cached_title_overlay: Control = null
var _overlay_lookup_cooldown: float = 0.0

# Center interactive parchment modal
var _modal_wrap: Control = null
var _modal_backdrop: ColorRect = null
var _modal_center: CenterContainer = null
var _modal_panel: PanelContainer = null
var _modal_title_lbl: Label = null
var _modal_subtitle_lbl: Label = null
var _modal_gold_lbl: Label = null
var _modal_close_btn: Button = null
var _modal_member_bar: HBoxContainer = null
var _modal_subtab_bar: HBoxContainer = null
var _modal_scroll: ScrollContainer = null
var _modal_list_vbox: VBoxContainer = null
var _modal_feedback_lbl: Label = null

# Toast notification
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_tween: Tween = null
var _toast_hide_token: int = 0

var _menu_open: bool = false
var _active_service: String = ""
var _selected_member_idx: int = 1 # Default to Aren (index 1 in GameState.party)
var _member_explicitly_selected: bool = false
var _bag_subtab: String = "items" # "items" | "gear" | "bounties"
var _last_feedback_msg: String = ""
var _last_feedback_ok: bool = true
var _qa_buttons: Dictionary = {} # key -> Button
var _repositioning_hud: bool = false


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_sync_ui_scale_from_gs()
	_build_ui()
	_connect_gamestate()
	_apply_layout()
	_refresh_all()
	_sync_hud_sub_layer_visibility()


func _process(delta: float) -> void:
	if _overlay_lookup_cooldown > 0.0:
		_overlay_lookup_cooldown = maxf(0.0, _overlay_lookup_cooldown - delta)
	_sync_hud_sub_layer_visibility()


func _sync_ui_scale_from_gs() -> void:
	var gs := _get_gs()
	if gs != null and gs.get("ui_scale") != null:
		_ui_scale = clampf(float(gs.get("ui_scale")), 0.8, 1.8)


func _get_gs() -> Node:
	return get_node_or_null("/root/GameState")


func _get_ui_scale() -> float:
	_sync_ui_scale_from_gs()
	return _ui_scale


func _resolve_theme() -> Theme:
	var gs := _get_gs()
	if gs != null and gs.get("ui_theme") is Theme:
		return gs.get("ui_theme") as Theme
	if ResourceLoader.exists(THEME_PATH):
		var loaded := ResourceLoader.load(THEME_PATH) as Theme
		if loaded != null:
			return loaded
	return Theme.new()


func _connect_gamestate() -> void:
	var gs := _get_gs()
	if gs == null:
		return
	if gs.has_signal("ui_scale_changed") and not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
		gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))
	if gs.has_signal("state_changed") and not gs.is_connected("state_changed", Callable(self, "_on_gamestate_changed")):
		gs.connect("state_changed", Callable(self, "_on_gamestate_changed"))


func _on_ui_scale_changed(new_scale: float) -> void:
	_ui_scale = clampf(new_scale, 0.8, 1.8)
	_apply_layout()
	_refresh_all()


func _on_gamestate_changed() -> void:
	_refresh_mini_bar()
	if _menu_open:
		_rebuild_modal_content()


func _play_sfx(key: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", key, 0.02, -1.5)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if _menu_open and kev.keycode == KEY_ESCAPE:
			close_menu()
			get_viewport().set_input_as_handled()
			return
		if _shortcuts_enabled and kev.keycode == KEY_B:
			if _menu_open and _active_service == "bag_equip":
				close_menu()
				get_viewport().set_input_as_handled()
			elif not _menu_open:
				open_service("bag_equip")
				get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# UI Construction
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	if _root != null:
		return

	var shared_theme := _resolve_theme()

	# Non-modal HUD widgets live on layer 9 (< TownHUD layer 10 / FF9SpeechBubble layer 10 / DialogueRunner layer 22)
	_hud_sub_layer = CanvasLayer.new()
	_hud_sub_layer.name = "TownShopHUDLayer"
	_hud_sub_layer.layer = HUD_SUB_LAYER_INDEX
	add_child(_hud_sub_layer)

	_hud_sub_root = Control.new()
	_hud_sub_root.name = "TownShopHUDRoot"
	_hud_sub_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_sub_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_sub_root.theme = shared_theme
	_hud_sub_layer.add_child(_hud_sub_root)

	_root = Control.new()
	_root.name = "TownShopUIRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = shared_theme
	add_child(_root)

	_build_mini_status_bar()
	_build_floor_pill()
	_build_modal_window()
	_build_toast()


func _make_card_style(bg_col: Color, border_col: Color, border_w: int = 2, pad_x: int = 14, pad_y: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _make_parchment_pill_style(pad_x: int = 16, pad_y: int = 11) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.945, 0.890, 0.773, 0.97)
	sb.border_color = Color("#4B3323")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _build_mini_status_bar() -> void:
	_mini_panel = PanelContainer.new()
	_mini_panel.name = "GoldPartyMiniPanel"
	_mini_panel.add_theme_stylebox_override("panel", _make_parchment_pill_style(16, 11))
	_mini_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_mini_panel.resized.connect(_on_top_right_hud_resized)
	_hud_sub_root.add_child(_mini_panel)

	_mini_vbox = VBoxContainer.new()
	_mini_vbox.name = "MiniVBox"
	_mini_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_vbox.add_theme_constant_override("separation", 10)
	_mini_panel.add_child(_mini_vbox)

	var top_row := HBoxContainer.new()
	top_row.name = "MiniTopRow"
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 12)
	_mini_vbox.add_child(top_row)

	_mini_gold_lbl = Label.new()
	_mini_gold_lbl.name = "MiniGoldLabel"
	_mini_gold_lbl.theme_type_variation = &"NumericLabel"
	_mini_gold_lbl.text = "金币: 320G"
	_mini_gold_lbl.add_theme_color_override("font_color", COL_GOLD_TEXT)
	_mini_gold_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mini_gold_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_mini_gold_lbl)

	_mini_bag_btn = Button.new()
	_mini_bag_btn.name = "MiniBagButton"
	_mini_bag_btn.theme_type_variation = &"SubCommandButton"
	_mini_bag_btn.focus_mode = Control.FOCUS_NONE
	_mini_bag_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mini_bag_btn.text = "[B] 行囊/装备"
	_mini_bag_btn.pressed.connect(func():
		if _menu_open and _active_service == "bag_equip":
			close_menu()
		else:
			open_service("bag_equip")
	)
	top_row.add_child(_mini_bag_btn)

	var bot_row := HBoxContainer.new()
	bot_row.name = "MiniBottomRow"
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_theme_constant_override("separation", 10)
	_mini_vbox.add_child(bot_row)

	_mini_aren_lbl = Label.new()
	_mini_aren_lbl.name = "MiniArenStatusLabel"
	_mini_aren_lbl.theme_type_variation = &"NumericLabel"
	_mini_aren_lbl.text = "艾伦 HP 180/180  MP 45/45"
	_mini_aren_lbl.add_theme_color_override("font_color", COL_INK)
	_mini_aren_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mini_aren_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bot_row.add_child(_mini_aren_lbl)

	_mini_bounty_lbl = Label.new()
	_mini_bounty_lbl.name = "MiniBountyBadge"
	_mini_bounty_lbl.theme_type_variation = &"HintLabel"
	_mini_bounty_lbl.text = ""
	_mini_bounty_lbl.visible = false
	_mini_bounty_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mini_bounty_lbl.add_theme_color_override("font_color", COL_OK)
	bot_row.add_child(_mini_bounty_lbl)


func _build_floor_pill() -> void:
	_floor_pill_panel = PanelContainer.new()
	_floor_pill_panel.name = "InteriorFloorPillPanel"
	_floor_pill_panel.add_theme_stylebox_override("panel", _make_parchment_pill_style(12, 7))
	_floor_pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_pill_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_floor_pill_panel.resized.connect(_on_top_right_hud_resized)
	_floor_pill_panel.visible = false
	_hud_sub_root.add_child(_floor_pill_panel)

	_floor_pill_hbox = HBoxContainer.new()
	_floor_pill_hbox.name = "FloorPillHBox"
	_floor_pill_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_pill_hbox.add_theme_constant_override("separation", 6)
	_floor_pill_panel.add_child(_floor_pill_hbox)


func _build_modal_window() -> void:
	_modal_wrap = Control.new()
	_modal_wrap.name = "TownServiceModalWrap"
	_modal_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_wrap.visible = false
	_root.add_child(_modal_wrap)

	_modal_backdrop = ColorRect.new()
	_modal_backdrop.name = "ModalWarmBackdrop"
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.11, 0.08, 0.06, 0.48)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close_menu()
	)
	_modal_wrap.add_child(_modal_backdrop)

	_modal_center = CenterContainer.new()
	_modal_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_wrap.add_child(_modal_center)

	_modal_panel = PanelContainer.new()
	_modal_panel.name = "TownServiceParchmentPanel"
	_modal_panel.theme_type_variation = &"ParchmentWindow"
	_modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_center.add_child(_modal_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.name = "ModalMainVBox"
	main_vbox.add_theme_constant_override("separation", 10)
	_modal_panel.add_child(main_vbox)

	# Header bar
	var header_hbox := HBoxContainer.new()
	header_hbox.name = "ModalHeaderHBox"
	header_hbox.add_theme_constant_override("separation", 12)
	main_vbox.add_child(header_hbox)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.add_theme_constant_override("separation", 2)
	header_hbox.add_child(title_vbox)

	_modal_title_lbl = Label.new()
	_modal_title_lbl.name = "ModalTitleLabel"
	_modal_title_lbl.theme_type_variation = &"TitleLabel"
	_modal_title_lbl.add_theme_color_override("font_color", COL_BRONZE)
	title_vbox.add_child(_modal_title_lbl)

	_modal_subtitle_lbl = Label.new()
	_modal_subtitle_lbl.name = "ModalSubtitleLabel"
	_modal_subtitle_lbl.theme_type_variation = &"HintLabel"
	_modal_subtitle_lbl.add_theme_color_override("font_color", COL_MUTED)
	title_vbox.add_child(_modal_subtitle_lbl)

	var gold_chip := PanelContainer.new()
	gold_chip.add_theme_stylebox_override("panel", _make_card_style(Color("#F6E9CE"), COL_CARD_BORDER, 2, 14, 6))
	gold_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_hbox.add_child(gold_chip)

	_modal_gold_lbl = Label.new()
	_modal_gold_lbl.name = "ModalGoldLabel"
	_modal_gold_lbl.theme_type_variation = &"NumericLabel"
	_modal_gold_lbl.add_theme_color_override("font_color", COL_GOLD_TEXT)
	_modal_gold_lbl.text = "当前金币: 320G"
	gold_chip.add_child(_modal_gold_lbl)

	_modal_close_btn = Button.new()
	_modal_close_btn.name = "ModalCloseButton"
	_modal_close_btn.theme_type_variation = &"SubCommandButton"
	_modal_close_btn.focus_mode = Control.FOCUS_NONE
	_modal_close_btn.text = "[ESC] 关闭"
	_modal_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_modal_close_btn.pressed.connect(close_menu)
	header_hbox.add_child(_modal_close_btn)

	main_vbox.add_child(HSeparator.new())

	_modal_member_bar = HBoxContainer.new()
	_modal_member_bar.name = "ModalMemberBar"
	_modal_member_bar.add_theme_constant_override("separation", 8)
	_modal_member_bar.visible = false
	main_vbox.add_child(_modal_member_bar)

	_modal_subtab_bar = HBoxContainer.new()
	_modal_subtab_bar.name = "ModalSubtabBar"
	_modal_subtab_bar.add_theme_constant_override("separation", 8)
	_modal_subtab_bar.visible = false
	main_vbox.add_child(_modal_subtab_bar)

	_modal_scroll = ScrollContainer.new()
	_modal_scroll.name = "ModalScroll"
	_modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(_modal_scroll)

	_modal_list_vbox = VBoxContainer.new()
	_modal_list_vbox.name = "ModalListVBox"
	_modal_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_list_vbox.add_theme_constant_override("separation", 8)
	_modal_scroll.add_child(_modal_list_vbox)

	main_vbox.add_child(HSeparator.new())

	var footer_hbox := HBoxContainer.new()
	footer_hbox.add_theme_constant_override("separation", 10)
	main_vbox.add_child(footer_hbox)

	_modal_feedback_lbl = Label.new()
	_modal_feedback_lbl.name = "ModalFeedbackLabel"
	_modal_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_feedback_lbl.add_theme_color_override("font_color", COL_MUTED)
	_modal_feedback_lbl.text = "点击左侧按钮执行购买、装备或委托操作"
	footer_hbox.add_child(_modal_feedback_lbl)

	var hint_lbl := Label.new()
	hint_lbl.theme_type_variation = &"HintLabel"
	hint_lbl.add_theme_color_override("font_color", COL_MUTED)
	hint_lbl.text = "快捷键：[B] 行囊/装备  |  [ESC] 关闭窗口"
	footer_hbox.add_child(hint_lbl)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "TownToastPanel"
	_toast_panel.theme_type_variation = &"ParchmentCompact"
	_toast_panel.add_theme_stylebox_override("panel", _make_card_style(Color("#F6E7C3", 0.97), Color("#B87E28"), 3, 18, 10))
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_panel.visible = false
	_toast_panel.modulate.a = 0.0
	_root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.name = "TownToastLabel"
	_toast_lbl.theme_type_variation = &"TitleLabel"
	_toast_lbl.add_theme_color_override("font_color", COL_BRONZE)
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_lbl.text = ""
	_toast_panel.add_child(_toast_lbl)


# ---------------------------------------------------------------------------
# Responsive Layout (Zero Overlap with LocationPanel / AudioSettingsBtn / Minimap)
# ---------------------------------------------------------------------------

func _apply_layout() -> void:
	if _root == null:
		return
	var sc := _get_ui_scale()
	var vp_size := Vector2(1920.0, 1080.0)
	var vp := get_viewport()
	if vp != null:
		var vr := vp.get_visible_rect().size
		if vr.x >= 640.0 and vr.y >= 480.0:
			vp_size = vr

	if _mini_vbox != null:
		_mini_vbox.add_theme_constant_override("separation", roundi(10.0 * sc))
	if _mini_panel != null:
		_mini_panel.add_theme_stylebox_override("panel", _make_parchment_pill_style(roundi(16.0 * sc), roundi(10.0 * sc)))
		if _mini_gold_lbl != null:
			_mini_gold_lbl.add_theme_font_size_override("font_size", roundi(17.0 * sc))
		if _mini_aren_lbl != null:
			_mini_aren_lbl.add_theme_font_size_override("font_size", roundi(14.5 * sc))
		if _mini_bounty_lbl != null:
			_mini_bounty_lbl.add_theme_font_size_override("font_size", roundi(13.0 * sc))
		if _mini_bag_btn != null:
			_mini_bag_btn.add_theme_font_size_override("font_size", roundi(14.0 * sc))
			_mini_bag_btn.custom_minimum_size = Vector2(0.0, roundi(32.0 * sc))
		_mini_panel.custom_minimum_size = Vector2(316.0 * sc, 0.0)
	if _floor_pill_panel != null:
		_floor_pill_panel.add_theme_stylebox_override("panel", _make_parchment_pill_style(roundi(12.0 * sc), roundi(7.0 * sc)))

	_reposition_top_right_hud()
	_reposition_top_right_hud.call_deferred()

	if _modal_panel != null:
		var modal_w := minf(vp_size.x * 0.86, 860.0 * sc)
		var modal_h := minf(vp_size.y * 0.80, 620.0 * sc)
		_modal_panel.custom_minimum_size = Vector2(modal_w, modal_h)
		if _modal_title_lbl != null:
			_modal_title_lbl.add_theme_font_size_override("font_size", roundi(21.0 * sc))
		if _modal_subtitle_lbl != null:
			_modal_subtitle_lbl.add_theme_font_size_override("font_size", roundi(14.0 * sc))
		if _modal_gold_lbl != null:
			_modal_gold_lbl.add_theme_font_size_override("font_size", roundi(17.0 * sc))
		if _modal_close_btn != null:
			_modal_close_btn.add_theme_font_size_override("font_size", roundi(15.0 * sc))
		if _modal_feedback_lbl != null:
			_modal_feedback_lbl.add_theme_font_size_override("font_size", roundi(14.5 * sc))

	if _toast_panel != null:
		_apply_toast_layout()


func _apply_toast_layout() -> void:
	if _toast_panel == null:
		return
	var sc := _get_ui_scale()
	if _toast_lbl != null:
		_toast_lbl.add_theme_font_size_override("font_size", roundi(16.0 * sc))
		_toast_lbl.custom_minimum_size = Vector2(260.0 * sc, 0.0)
	_toast_panel.reset_size()
	var t_sz := _toast_panel.get_combined_minimum_size()
	var tw := clampf(t_sz.x, 300.0 * sc, 520.0 * sc)
	var th := maxf(t_sz.y, 48.0 * sc)
	_toast_panel.offset_right = -28.0
	_toast_panel.offset_left = -(28.0 + tw)
	_toast_panel.offset_bottom = -28.0
	_toast_panel.offset_top = -(28.0 + th)


func _on_top_right_hud_resized() -> void:
	if not _repositioning_hud:
		_reposition_top_right_hud.call_deferred()


func _reposition_top_right_hud() -> void:
	if _root == null or _repositioning_hud:
		return
	_repositioning_hud = true
	var sc := _get_ui_scale()
	var map_sc := clampf(sc, 0.85, 1.28)
	# Reserve top-right area used by AudioSettingsBtn and TownMinimapOverlay
	var right_reserve := maxf(204.0 * map_sc + 92.0, 196.0 * sc + 48.0) + 22.0

	var mini_bot := 22.0 + 96.0 * sc
	if _mini_panel != null:
		var m_sz := _mini_panel.get_combined_minimum_size()
		var mini_w := maxf(m_sz.x, 316.0 * sc)
		var mini_h := m_sz.y
		_mini_panel.offset_right = -right_reserve
		_mini_panel.offset_left = -(right_reserve + mini_w)
		_mini_panel.offset_top = 22.0
		_mini_panel.offset_bottom = 22.0 + mini_h
		mini_bot = _mini_panel.offset_bottom

	if _floor_pill_panel != null:
		var fp_sz := _floor_pill_panel.get_combined_minimum_size()
		var fp_w := maxf(fp_sz.x, 220.0 * sc)
		var fp_h := fp_sz.y
		var gap_px := float(maxi(12, roundi(14.0 * sc)))
		_floor_pill_panel.offset_right = -right_reserve
		_floor_pill_panel.offset_left = -(right_reserve + fp_w)
		_floor_pill_panel.offset_top = mini_bot + gap_px
		_floor_pill_panel.offset_bottom = mini_bot + gap_px + fp_h
	_repositioning_hud = false


func _refresh_overlay_refs() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var search_root: Node = tree.current_scene
	if search_root == null:
		search_root = get_parent()
	if search_root == null:
		search_root = tree.root
	if not is_instance_valid(_cached_speech_bubble):
		_cached_speech_bubble = search_root.find_child("FF9SpeechBubble", true, false) as Control
	if not is_instance_valid(_cached_dialogue_runner):
		_cached_dialogue_runner = search_root.find_child("DialogueRunner", true, false)
	if not is_instance_valid(_cached_event_cg):
		_cached_event_cg = search_root.find_child("EventCgOverlay", true, false)
	if not is_instance_valid(_cached_title_overlay):
		_cached_title_overlay = search_root.find_child("TitleOverlay", true, false) as Control


func _should_suppress_mini_hud() -> bool:
	if not _hud_visible:
		return true
	if _overlay_lookup_cooldown <= 0.0 and (
		not is_instance_valid(_cached_speech_bubble)
		or not is_instance_valid(_cached_dialogue_runner)
		or not is_instance_valid(_cached_event_cg)
		or not is_instance_valid(_cached_title_overlay)
	):
		_overlay_lookup_cooldown = 0.25
		_refresh_overlay_refs()

	if is_instance_valid(_cached_title_overlay) and _cached_title_overlay.visible:
		return true
	if is_instance_valid(_cached_speech_bubble) and _cached_speech_bubble.visible:
		return true
	if is_instance_valid(_cached_dialogue_runner):
		if _cached_dialogue_runner.has_method("is_active") and bool(_cached_dialogue_runner.call("is_active")):
			return true
		if _cached_dialogue_runner is CanvasLayer and (_cached_dialogue_runner as CanvasLayer).visible:
			return true
	if is_instance_valid(_cached_event_cg):
		if _cached_event_cg.has_method("is_cg_visible") and bool(_cached_event_cg.call("is_cg_visible")):
			return true
		if _cached_event_cg is CanvasLayer and (_cached_event_cg as CanvasLayer).visible:
			return true
	return false


func _sync_hud_sub_layer_visibility() -> void:
	var suppressed := _should_suppress_mini_hud()
	var show_sub := _hud_visible and not suppressed
	if _hud_sub_layer != null:
		_hud_sub_layer.visible = show_sub
	if _mini_panel != null:
		_mini_panel.visible = show_sub
	if _floor_pill_panel != null:
		_floor_pill_panel.visible = show_sub and _floor_visible and not _floor_labels.is_empty() and not _menu_open


# ---------------------------------------------------------------------------
# Public API (Controller / Stage 1B / Stage 2 QA)
# ---------------------------------------------------------------------------

func set_hud_visible(vis: bool) -> void:
	_hud_visible = vis
	_sync_hud_sub_layer_visibility()


func set_shortcuts_enabled(enabled: bool) -> void:
	_shortcuts_enabled = enabled


func _ensure_floor_chip_styles() -> void:
	if _floor_chip_active_sb == null:
		_floor_chip_active_sb = _make_card_style(COL_CARD_HIGHLIGHT, COL_BRONZE, 2, 10, 4)
	if _floor_chip_inactive_sb == null:
		_floor_chip_inactive_sb = _make_card_style(Color("#EDE0C4"), Color("#B09670"), 1, 8, 4)


func set_floor_indicator(visible_flag: bool, floor_labels: Array, active_idx: int) -> void:
	var next_labels: Array[String] = []
	for lbl_var in floor_labels:
		next_labels.append(str(lbl_var))
	var next_active := clampi(active_idx, 0, maxi(0, next_labels.size() - 1))

	if visible_flag == _floor_visible and next_active == _floor_active_idx and next_labels == _floor_labels:
		return

	_floor_visible = visible_flag
	_floor_active_idx = next_active

	if not visible_flag or next_labels.is_empty():
		if _floor_labels != next_labels:
			_floor_labels = next_labels
			_floor_chips.clear()
			if _floor_pill_hbox != null:
				for ch in _floor_pill_hbox.get_children():
					_floor_pill_hbox.remove_child(ch)
					ch.queue_free()
		_sync_hud_sub_layer_visibility()
		return

	if next_labels == _floor_labels and _floor_chips.size() == next_labels.size():
		_update_floor_chips_in_place()
		_sync_hud_sub_layer_visibility()
		return

	_floor_labels = next_labels
	_rebuild_floor_pill()
	_reposition_top_right_hud()
	_sync_hud_sub_layer_visibility()


func _update_floor_chips_in_place() -> void:
	_ensure_floor_chip_styles()
	for i in range(_floor_chips.size()):
		var entry := _floor_chips[i]
		var chip := entry.get("panel") as PanelContainer
		var lbl := entry.get("label") as Label
		if chip == null or lbl == null:
			continue
		var is_active := (i == _floor_active_idx)
		var target_sb := _floor_chip_active_sb if is_active else _floor_chip_inactive_sb
		chip.add_theme_stylebox_override("panel", target_sb)
		if is_active:
			lbl.text = "★ " + _floor_labels[i]
			lbl.add_theme_color_override("font_color", Color("#4B2810"))
		else:
			lbl.text = _floor_labels[i]
			lbl.add_theme_color_override("font_color", COL_MUTED)


func _rebuild_floor_pill() -> void:
	if _floor_pill_panel == null or _floor_pill_hbox == null:
		return
	for ch in _floor_pill_hbox.get_children():
		_floor_pill_hbox.remove_child(ch)
		ch.queue_free()
	_floor_chips.clear()

	if not _floor_visible or _floor_labels.is_empty() or not _hud_visible:
		_floor_pill_panel.visible = false
		return

	_ensure_floor_chip_styles()
	var sc := _get_ui_scale()
	for i in range(_floor_labels.size()):
		if i > 0:
			var sep_lbl := Label.new()
			sep_lbl.theme_type_variation = &"HintLabel"
			sep_lbl.text = "|"
			sep_lbl.add_theme_font_size_override("font_size", roundi(13.0 * sc))
			sep_lbl.add_theme_color_override("font_color", COL_MUTED)
			_floor_pill_hbox.add_child(sep_lbl)

		var is_active := (i == _floor_active_idx)
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", _floor_chip_active_sb if is_active else _floor_chip_inactive_sb)
		_floor_pill_hbox.add_child(chip)

		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", roundi(13.5 * sc))
		if is_active:
			lbl.text = "★ " + _floor_labels[i]
			lbl.add_theme_color_override("font_color", Color("#4B2810"))
		else:
			lbl.text = _floor_labels[i]
			lbl.add_theme_color_override("font_color", COL_MUTED)
		chip.add_child(lbl)
		_floor_chips.append({"panel": chip, "label": lbl})

	_floor_pill_panel.visible = true


func show_toast(msg: String, duration_sec: float = 2.6) -> void:
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_apply_toast_layout()
	_toast_panel.visible = true
	if _toast_tween != null and is_instance_valid(_toast_tween):
		_toast_tween.kill()
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.set_ignore_time_scale(true)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.16)

	_toast_hide_token += 1
	var my_token := _toast_hide_token
	var dur := maxf(0.4, duration_sec)
	if is_inside_tree():
		get_tree().create_timer(dur, true).timeout.connect(func():
			if my_token != _toast_hide_token or not is_instance_valid(self) or not is_instance_valid(_toast_panel):
				return
			if _toast_tween != null and is_instance_valid(_toast_tween):
				_toast_tween.kill()
			_toast_tween = create_tween()
			_toast_tween.set_ignore_time_scale(true)
			_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.25)
			_toast_tween.finished.connect(func():
				if my_token == _toast_hide_token and is_instance_valid(_toast_panel):
					_toast_panel.visible = false
			)
		)


func open_service(service_type: String) -> void:
	var clean_type := service_type.strip_edges()
	if not SERVICE_META.has(clean_type):
		clean_type = "bag_equip"
	_active_service = clean_type
	_menu_open = true
	_member_explicitly_selected = false
	_last_feedback_msg = ""
	_last_feedback_ok = true
	var gs := _get_gs()
	if gs != null and gs.has_method("get_member_index_by_id"):
		var aren_idx := int(gs.call("get_member_index_by_id", "aren"))
		if aren_idx >= 0 and (_selected_member_idx < 0 or _selected_member_idx >= 3):
			_selected_member_idx = aren_idx
	if _modal_wrap != null:
		_modal_wrap.visible = true
	_refresh_all()
	_apply_layout()
	_sync_hud_sub_layer_visibility()
	_play_sfx("menu_open")
	menu_opened.emit(_active_service)


func close_menu() -> void:
	if not _menu_open:
		return
	_menu_open = false
	_active_service = ""
	if _modal_wrap != null:
		_modal_wrap.visible = false
	_sync_hud_sub_layer_visibility()
	_play_sfx("cancel")
	menu_closed.emit()


func is_menu_open() -> bool:
	return _menu_open


func get_active_service() -> String:
	return _active_service


func refresh_ui() -> void:
	_refresh_all()


# ---------------------------------------------------------------------------
# Refresh & Content Builders
# ---------------------------------------------------------------------------

func _refresh_all() -> void:
	_refresh_mini_bar()
	if _menu_open:
		_rebuild_modal_content()


func _refresh_mini_bar() -> void:
	var gs := _get_gs()
	if gs == null:
		return
	var cur_gold := int(gs.get("gold"))
	if _mini_gold_lbl != null:
		_mini_gold_lbl.text = "金币: %dG" % cur_gold

	if _mini_aren_lbl != null and gs.has_method("get_member_effective_stats"):
		var aren_idx := int(gs.call("get_member_index_by_id", "aren"))
		if aren_idx < 0:
			aren_idx = 0
		var st: Dictionary = gs.call("get_member_effective_stats", aren_idx) as Dictionary
		if not st.is_empty():
			_mini_aren_lbl.text = "%s HP %d/%d  MP %d/%d" % [
				str(st.get("name", "艾伦")),
				int(st.get("hp", 0)),
				int(st.get("max_hp", 0)),
				int(st.get("mp", 0)),
				int(st.get("max_mp", 0)),
			]

	if _mini_bounty_lbl != null and gs.has_method("get_bounty_status"):
		var ready_cnt := 0
		var active_cnt := 0
		var accepted_arr: Array = gs.get("accepted_bounties") as Array
		for bid_var in accepted_arr:
			var bst: Dictionary = gs.call("get_bounty_status", str(bid_var)) as Dictionary
			if str(bst.get("state", "")) == "ready":
				ready_cnt += 1
			elif str(bst.get("state", "")) == "active":
				active_cnt += 1
		if ready_cnt > 0:
			_mini_bounty_lbl.text = "可领赏 %d" % ready_cnt
			_mini_bounty_lbl.add_theme_color_override("font_color", COL_OK)
			_mini_bounty_lbl.visible = true
		elif active_cnt > 0:
			_mini_bounty_lbl.text = "委托 %d" % active_cnt
			_mini_bounty_lbl.add_theme_color_override("font_color", COL_BRONZE)
			_mini_bounty_lbl.visible = true
		else:
			_mini_bounty_lbl.visible = false

	_reposition_top_right_hud()


func _clear_container(box: Node) -> void:
	if box == null:
		return
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


func _rebuild_modal_content() -> void:
	var gs := _get_gs()
	if gs == null or _modal_list_vbox == null:
		return

	var meta: Dictionary = SERVICE_META.get(_active_service, SERVICE_META["bag_equip"]) as Dictionary
	if _modal_title_lbl != null:
		_modal_title_lbl.text = str(meta.get("title", "晨风镇服务"))
	if _modal_subtitle_lbl != null:
		_modal_subtitle_lbl.text = str(meta.get("subtitle", ""))
	if _modal_gold_lbl != null:
		_modal_gold_lbl.text = "当前金币: %dG" % int(gs.get("gold"))

	if _modal_feedback_lbl != null:
		if _last_feedback_msg.is_empty():
			_modal_feedback_lbl.text = "点击项目即可操作，属性与金币实时同步更新"
			_modal_feedback_lbl.add_theme_color_override("font_color", COL_MUTED)
		else:
			_modal_feedback_lbl.text = _last_feedback_msg
			_modal_feedback_lbl.add_theme_color_override("font_color", COL_OK if _last_feedback_ok else COL_WARN)

	_qa_buttons.clear()
	_clear_container(_modal_member_bar)
	_clear_container(_modal_subtab_bar)
	_clear_container(_modal_list_vbox)

	var show_member_bar := (_active_service == "weapon_shop" or _active_service == "bag_equip")
	if _modal_member_bar != null:
		_modal_member_bar.visible = show_member_bar
		if show_member_bar:
			_populate_member_bar(gs)

	var show_subtabs := (_active_service == "bag_equip")
	if _modal_subtab_bar != null:
		_modal_subtab_bar.visible = show_subtabs
		if show_subtabs:
			_populate_bag_subtabs()

	match _active_service:
		"weapon_shop":
			_populate_weapon_shop(gs)
		"item_shop":
			_populate_item_shop(gs)
		"alchemy_synth":
			_populate_alchemy_synth(gs)
		"inn_service":
			_populate_inn_service(gs)
		"guild_bounties":
			_populate_guild_bounties(gs)
		"cathedral_blessing":
			_populate_cathedral_blessing(gs)
		"bag_equip":
			_populate_bag_equip(gs)


func _populate_member_bar(gs: Node) -> void:
	var sc := _get_ui_scale()
	var party_arr: Array = gs.get("party") as Array
	_selected_member_idx = clampi(_selected_member_idx, 0, maxi(0, party_arr.size() - 1))

	for i in range(party_arr.size()):
		var st: Dictionary = gs.call("get_member_effective_stats", i) as Dictionary
		var cap_i := i
		var is_sel := (i == _selected_member_idx)
		var btn := Button.new()
		btn.theme_type_variation = &"LimitReadyButton" if is_sel else &"SubCommandButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", roundi(15.0 * sc))
		btn.text = "%s (%s)  攻击 %d  防御 %d  HP %d/%d" % [
			str(st.get("name", "")),
			str(st.get("role", "")),
			int(st.get("atk", 0)),
			int(st.get("def", 0)),
			int(st.get("hp", 0)),
			int(st.get("max_hp", 0)),
		]
		btn.pressed.connect(func():
			_selected_member_idx = cap_i
			_member_explicitly_selected = true
			_play_sfx("cursor_move")
			_rebuild_modal_content()
		)
		_modal_member_bar.add_child(btn)


func _populate_bag_subtabs() -> void:
	var sc := _get_ui_scale()
	var tabs := [
		{"id": "items", "label": "消耗道具与使用"},
		{"id": "gear", "label": "已拥有装备与穿戴"},
		{"id": "bounties", "label": "公会委托进度"},
	]
	for t in tabs:
		var tid := str(t["id"])
		var btn := Button.new()
		btn.theme_type_variation = &"LimitReadyButton" if _bag_subtab == tid else &"SubCommandButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", roundi(15.0 * sc))
		btn.text = str(t["label"])
		btn.pressed.connect(func():
			_bag_subtab = tid
			_play_sfx("cursor_move")
			_rebuild_modal_content()
		)
		_modal_subtab_bar.add_child(btn)


func _make_row_card(highlight: bool = false) -> PanelContainer:
	var card := PanelContainer.new()
	var bg := Color("#F4E8CA") if highlight else COL_CARD_BG
	var bd := Color("#B87E28") if highlight else COL_CARD_BORDER
	card.add_theme_stylebox_override("panel", _make_card_style(bg, bd, 2, 14, 10))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


func _make_label(text_val: String, variation: StringName, font_sz: int, col: Color) -> Label:
	var lbl := Label.new()
	if not String(variation).is_empty():
		lbl.theme_type_variation = variation
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _populate_weapon_shop(gs: Node) -> void:
	var sc := _get_ui_scale()
	var cur_gold := int(gs.get("gold"))
	var owned_gear: Array = gs.get("owned_gear") as Array
	var eq_weapons: Array = gs.get("equipped_weapons") as Array
	var eq_armors: Array = gs.get("equipped_armors") as Array
	var catalog: Dictionary = gs.get("WEAPON_ARMOR_CATALOG") as Dictionary

	# Current selected member equipped summary strip
	var sel_stats: Dictionary = gs.call("get_member_effective_stats", _selected_member_idx) as Dictionary
	var summary_card := _make_row_card(true)
	_modal_list_vbox.add_child(summary_card)
	var sum_lbl := _make_label(
		"当前选定：%s  |  已装备武器：%s  |  已装备防具：%s  |  有效属性：攻击 %d / 防御 %d / 生命 %d" % [
			str(sel_stats.get("name", "")),
			str(sel_stats.get("weapon_name", "")),
			str(sel_stats.get("armor_name", "")),
			int(sel_stats.get("atk", 0)),
			int(sel_stats.get("def", 0)),
			int(sel_stats.get("max_hp", 0)),
		],
		&"NumericLabel",
		roundi(15.0 * sc),
		COL_BRONZE
	)
	sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_card.add_child(sum_lbl)

	for gid_var in catalog.keys():
		var gid := str(gid_var)
		var g: Dictionary = catalog[gid_var] as Dictionary
		if not bool(g.get("shop_listed", false)):
			continue
		var slot_label := "武器" if str(g.get("slot", "weapon")) == "weapon" else "防具"
		var price := int(g.get("price", 0))
		var is_owned := (gid in owned_gear)
		var equipped_by := ""
		for pi in range(3):
			if (pi < eq_weapons.size() and str(eq_weapons[pi]) == gid) or (pi < eq_armors.size() and str(eq_armors[pi]) == gid):
				var p_arr: Array = gs.get("party") as Array
				if pi < p_arr.size():
					equipped_by = str((p_arr[pi] as Dictionary).get("name", ""))
					break

		var card := _make_row_card(not equipped_by.is_empty())
		_modal_list_vbox.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 2)
		row.add_child(info_vbox)

		var title_txt := "[%s] %s" % [slot_label, str(g.get("name", gid))]
		if not equipped_by.is_empty():
			title_txt += "  （%s 已装备）" % equipped_by
		elif is_owned:
			title_txt += "  （已拥有）"
		info_vbox.add_child(_make_label(title_txt, &"TitleLabel", roundi(17.5 * sc), COL_BRONZE))
		info_vbox.add_child(_make_label(str(g.get("desc", "")), &"HintLabel", roundi(14.5 * sc), COL_INK))

		var price_lbl := _make_label("%dG" % price, &"NumericLabel", roundi(17.0 * sc), COL_GOLD_TEXT)
		price_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(price_lbl)

		var btn := Button.new()
		btn.theme_type_variation = &"CommandButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(148.0 * sc, 42.0 * sc)
		btn.add_theme_font_size_override("font_size", roundi(15.0 * sc))
		var cap_gid := gid
		var target_arg := _selected_member_idx if _member_explicitly_selected else -1
		if is_owned:
			btn.text = "换上装备"
			btn.pressed.connect(func(): _execute_equip_gear(cap_gid, target_arg))
		else:
			btn.text = "购买并装备"
			btn.disabled = (cur_gold < price)
			btn.pressed.connect(func(): _execute_buy_gear(cap_gid, target_arg))
		row.add_child(btn)
		_qa_buttons["gear_" + gid] = btn


func _populate_item_shop(gs: Node) -> void:
	var sc := _get_ui_scale()
	var cur_gold := int(gs.get("gold"))
	var catalog: Dictionary = gs.get("ITEM_SHOP_CATALOG") as Dictionary

	for iid_var in catalog.keys():
		var iid := str(iid_var)
		var cat: Dictionary = catalog[iid_var] as Dictionary
		if not bool(cat.get("shop_listed", true)):
			continue
		var unit_price := int(cat.get("price", 0))
		var have_cnt := int(gs.call("get_item_count", iid))

		var card := _make_row_card()
		_modal_list_vbox.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 2)
		row.add_child(info_vbox)

		info_vbox.add_child(_make_label(
			"%s   （行囊持有: %d）" % [str(cat.get("name", iid)), have_cnt],
			&"TitleLabel",
			roundi(17.5 * sc),
			COL_BRONZE
		))
		info_vbox.add_child(_make_label(str(cat.get("desc", "")), &"HintLabel", roundi(14.5 * sc), COL_INK))

		var price_lbl := _make_label("单价 %dG" % unit_price, &"NumericLabel", roundi(16.0 * sc), COL_GOLD_TEXT)
		price_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(price_lbl)

		var cap_iid := iid
		var btn1 := Button.new()
		btn1.theme_type_variation = &"CommandButton"
		btn1.focus_mode = Control.FOCUS_NONE
		btn1.custom_minimum_size = Vector2(106.0 * sc, 40.0 * sc)
		btn1.add_theme_font_size_override("font_size", roundi(15.0 * sc))
		btn1.text = "购买 ×1"
		btn1.disabled = (cur_gold < unit_price)
		btn1.pressed.connect(func(): _execute_buy_item(cap_iid, 1))
		row.add_child(btn1)
		_qa_buttons["item_" + iid] = btn1

		var btn3 := Button.new()
		btn3.theme_type_variation = &"SubCommandButton"
		btn3.focus_mode = Control.FOCUS_NONE
		btn3.custom_minimum_size = Vector2(106.0 * sc, 40.0 * sc)
		btn3.add_theme_font_size_override("font_size", roundi(14.5 * sc))
		btn3.text = "购买 ×3"
		btn3.disabled = (cur_gold < unit_price * 3)
		btn3.pressed.connect(func(): _execute_buy_item(cap_iid, 3))
		row.add_child(btn3)


func _populate_alchemy_synth(gs: Node) -> void:
	var sc := _get_ui_scale()
	var cur_gold := int(gs.get("gold"))
	var synth_cnt := int(gs.get("total_syntheses"))
	var recipes: Dictionary = gs.get("ALCHEMY_RECIPES") as Dictionary
	var item_cat: Dictionary = gs.get("ITEM_SHOP_CATALOG") as Dictionary

	var top_card := _make_row_card(true)
	_modal_list_vbox.add_child(top_card)
	top_card.add_child(_make_label(
		"累计炼金调和次数：%d   |   行囊治疗草药：%d   |   魔力以太：%d" % [
			synth_cnt,
			int(gs.call("get_item_count", "herb")),
			int(gs.call("get_item_count", "ether")),
		],
		&"NumericLabel",
		roundi(15.5 * sc),
		COL_BRONZE
	))

	for rid_var in recipes.keys():
		var rid := str(rid_var)
		var rec: Dictionary = recipes[rid_var] as Dictionary
		var gold_cost := int(rec.get("gold_cost", 0))
		var ings: Dictionary = rec.get("ingredients", {}) as Dictionary
		var out_id := str(rec.get("output_id", ""))
		var have_out := int(gs.call("get_item_count", out_id))

		var has_all_ings := (cur_gold >= gold_cost)
		var ing_parts: Array[String] = []
		for req_k in ings.keys():
			var req_id := str(req_k)
			var req_q := int(ings[req_k])
			var have_q := int(gs.call("get_item_count", req_id))
			if have_q < req_q:
				has_all_ings = false
			var req_name := str((item_cat.get(req_id, {}) as Dictionary).get("name", req_id))
			ing_parts.append("%s %d/%d" % [req_name, have_q, req_q])

		var card := _make_row_card()
		_modal_list_vbox.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 2)
		row.add_child(info_vbox)

		info_vbox.add_child(_make_label(
			"%s  （成品持有: %d）" % [str(rec.get("name", rid)), have_out],
			&"TitleLabel",
			roundi(17.5 * sc),
			COL_BRONZE
		))
		info_vbox.add_child(_make_label(str(rec.get("desc", "")), &"HintLabel", roundi(14.5 * sc), COL_INK))
		info_vbox.add_child(_make_label(
			"当前素材：" + "  +  ".join(ing_parts) + "   |   调和费 %dG" % gold_cost,
			&"NumericLabel",
			roundi(14.0 * sc),
			COL_OK if has_all_ings else COL_WARN
		))

		var cap_rid := rid
		var btn := Button.new()
		btn.theme_type_variation = &"CommandButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(138.0 * sc, 42.0 * sc)
		btn.add_theme_font_size_override("font_size", roundi(15.0 * sc))
		btn.text = "炼金合成"
		btn.disabled = not has_all_ings
		btn.pressed.connect(func(): _execute_synthesize(cap_rid))
		row.add_child(btn)
		_qa_buttons["synth_" + rid] = btn


func _populate_party_status_cards(gs: Node) -> void:
	var sc := _get_ui_scale()
	var party_arr: Array = gs.get("party") as Array
	for i in range(party_arr.size()):
		var st: Dictionary = gs.call("get_member_effective_stats", i) as Dictionary
		var card := _make_row_card()
		_modal_list_vbox.add_child(card)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		card.add_child(hbox)

		var name_lbl := _make_label(
			"%s（%s）" % [str(st.get("name", "")), str(st.get("role", ""))],
			&"TitleLabel",
			roundi(16.5 * sc),
			COL_BRONZE
		)
		name_lbl.custom_minimum_size = Vector2(175.0 * sc, 0.0)
		hbox.add_child(name_lbl)

		var bars_hbox := HBoxContainer.new()
		bars_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bars_hbox.add_theme_constant_override("separation", 12)
		hbox.add_child(bars_hbox)

		var hp_bar := ProgressBar.new()
		hp_bar.theme_type_variation = &"HPBar"
		hp_bar.show_percentage = false
		hp_bar.max_value = maxf(1.0, float(st.get("max_hp", 1)))
		hp_bar.value = float(st.get("hp", 0))
		hp_bar.custom_minimum_size = Vector2(140.0 * sc, 16.0 * sc)
		hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bars_hbox.add_child(hp_bar)

		bars_hbox.add_child(_make_label(
			"HP %d/%d" % [int(st.get("hp", 0)), int(st.get("max_hp", 0))],
			&"NumericLabel",
			roundi(14.5 * sc),
			COL_INK
		))

		var mp_bar := ProgressBar.new()
		mp_bar.theme_type_variation = &"MPBar"
		mp_bar.show_percentage = false
		mp_bar.max_value = maxf(1.0, float(st.get("max_mp", 1)))
		mp_bar.value = float(st.get("mp", 0))
		mp_bar.custom_minimum_size = Vector2(110.0 * sc, 16.0 * sc)
		mp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bars_hbox.add_child(mp_bar)

		bars_hbox.add_child(_make_label(
			"MP %d/%d" % [int(st.get("mp", 0)), int(st.get("max_mp", 0))],
			&"NumericLabel",
			roundi(14.5 * sc),
			COL_INK
		))


func _populate_inn_service(gs: Node) -> void:
	var sc := _get_ui_scale()
	var cur_gold := int(gs.get("gold"))
	var rests := int(gs.get("total_inn_rests"))

	_populate_party_status_cards(gs)

	var action_card := _make_row_card(true)
	_modal_list_vbox.add_child(action_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	action_card.add_child(row)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 3)
	row.add_child(info_vbox)

	info_vbox.add_child(_make_label("晨风旅馆单晚包房休息（已休息 %d 次）" % rests, &"TitleLabel", roundi(17.5 * sc), COL_BRONZE))
	info_vbox.add_child(_make_label("恢复全员所有生命值与魔力值，消除战斗疲惫。", &"HintLabel", roundi(14.5 * sc), COL_INK))

	var rest_btn := Button.new()
	rest_btn.theme_type_variation = &"CommandButton"
	rest_btn.focus_mode = Control.FOCUS_NONE
	rest_btn.custom_minimum_size = Vector2(210.0 * sc, 46.0 * sc)
	rest_btn.add_theme_font_size_override("font_size", roundi(16.0 * sc))
	rest_btn.text = "花费 30G 入住休息"
	rest_btn.disabled = (cur_gold < 30)
	rest_btn.pressed.connect(func(): _execute_inn_rest())
	row.add_child(rest_btn)
	_qa_buttons["inn_rest"] = rest_btn


func _populate_cathedral_blessing(gs: Node) -> void:
	var sc := _get_ui_scale()
	_populate_party_status_cards(gs)

	var action_card := _make_row_card(true)
	_modal_list_vbox.add_child(action_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	action_card.add_child(row)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 3)
	row.add_child(info_vbox)

	info_vbox.add_child(_make_label("晨风大圣堂 · 免费风铃祝福", &"TitleLabel", roundi(17.5 * sc), COL_BRONZE))
	info_vbox.add_child(_make_label("向风铃圣像祈祷，不消耗任何金币即可使全队生命与魔力恢复如初。", &"HintLabel", roundi(14.5 * sc), COL_INK))

	var bless_btn := Button.new()
	bless_btn.theme_type_variation = &"CommandButton"
	bless_btn.focus_mode = Control.FOCUS_NONE
	bless_btn.custom_minimum_size = Vector2(210.0 * sc, 46.0 * sc)
	bless_btn.add_theme_font_size_override("font_size", roundi(16.0 * sc))
	bless_btn.text = "圣堂免费祈福恢复"
	bless_btn.pressed.connect(func(): _execute_cathedral_bless())
	row.add_child(bless_btn)
	_qa_buttons["cathedral_bless"] = bless_btn


func _populate_guild_bounties(gs: Node) -> void:
	var sc := _get_ui_scale()
	var bounties: Dictionary = gs.get("GUILD_BOUNTIES") as Dictionary
	var item_cat: Dictionary = gs.get("ITEM_SHOP_CATALOG") as Dictionary

	for bid_var in bounties.keys():
		var bid := str(bid_var)
		var st: Dictionary = gs.call("get_bounty_status", bid) as Dictionary
		var state_str := str(st.get("state", "available"))
		var prog := int(st.get("progress", 0))
		var tgt := int(st.get("target", 1))
		var r_gold := int(st.get("reward_gold", 0))
		var r_item := str(st.get("reward_item_id", ""))
		var r_qty := int(st.get("reward_item_qty", 0))

		var reward_txt := "+%dG" % r_gold
		if not r_item.is_empty() and r_qty > 0:
			var r_name := str((item_cat.get(r_item, {}) as Dictionary).get("name", r_item))
			reward_txt += " + %s×%d" % [r_name, r_qty]

		var state_tag := "可接取"
		var tag_col := COL_BRONZE
		if state_str == "ready":
			state_tag = "已达标 · 可领赏"
			tag_col = COL_OK
		elif state_str == "active":
			state_tag = "进行中"
			tag_col = COL_GOLD_TEXT
		elif state_str == "completed":
			state_tag = "已完成"
			tag_col = COL_MUTED

		var card := _make_row_card(state_str == "ready")
		_modal_list_vbox.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 2)
		row.add_child(info_vbox)

		info_vbox.add_child(_make_label(
			"%s  [%s]" % [str(st.get("title", bid)), state_tag],
			&"TitleLabel",
			roundi(17.5 * sc),
			tag_col
		))
		info_vbox.add_child(_make_label(str(st.get("desc", "")), &"HintLabel", roundi(14.5 * sc), COL_INK))
		info_vbox.add_child(_make_label(
			"进度: %d / %d   |   赏金: %s" % [prog, tgt, reward_txt],
			&"NumericLabel",
			roundi(14.5 * sc),
			COL_GOLD_TEXT
		))

		var cap_bid := bid
		var btn := Button.new()
		btn.theme_type_variation = &"LimitReadyButton" if state_str == "ready" else &"CommandButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(142.0 * sc, 42.0 * sc)
		btn.add_theme_font_size_override("font_size", roundi(15.0 * sc))
		if state_str == "available":
			btn.text = "接取委托"
		elif state_str == "ready":
			btn.text = "领取赏金"
		elif state_str == "active":
			btn.text = "进行中"
			btn.disabled = true
		else:
			btn.text = "已领赏"
			btn.disabled = true
		btn.pressed.connect(func(): _execute_bounty_action(cap_bid))
		row.add_child(btn)
		_qa_buttons["bounty_" + bid] = btn


func _populate_bag_equip(gs: Node) -> void:
	var sc := _get_ui_scale()
	var sel_stats: Dictionary = gs.call("get_member_effective_stats", _selected_member_idx) as Dictionary

	var summary_card := _make_row_card(true)
	_modal_list_vbox.add_child(summary_card)
	var sum_lbl := _make_label(
		"%s (%s)  |  生命 %d/%d  |  魔力 %d/%d  |  攻击 %d (+%d)  |  防御 %d (+%d)  |  武器: %s  |  防具: %s" % [
			str(sel_stats.get("name", "")),
			str(sel_stats.get("role", "")),
			int(sel_stats.get("hp", 0)),
			int(sel_stats.get("max_hp", 0)),
			int(sel_stats.get("mp", 0)),
			int(sel_stats.get("max_mp", 0)),
			int(sel_stats.get("atk", 0)),
			int(sel_stats.get("atk_bonus", 0)),
			int(sel_stats.get("def", 0)),
			int(sel_stats.get("def_bonus", 0)),
			str(sel_stats.get("weapon_name", "")),
			str(sel_stats.get("armor_name", "")),
		],
		&"NumericLabel",
		roundi(14.5 * sc),
		COL_BRONZE
	)
	sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_card.add_child(sum_lbl)

	if _bag_subtab == "bounties":
		_populate_guild_bounties(gs)
		return

	if _bag_subtab == "gear":
		var owned: Array = gs.get("owned_gear") as Array
		var catalog: Dictionary = gs.get("WEAPON_ARMOR_CATALOG") as Dictionary
		var eq_weapons: Array = gs.get("equipped_weapons") as Array
		var eq_armors: Array = gs.get("equipped_armors") as Array
		for gid_var in owned:
			var gid := str(gid_var)
			var g: Dictionary = catalog.get(gid, {}) as Dictionary
			if g.is_empty():
				continue
			var slot_label := "武器" if str(g.get("slot", "weapon")) == "weapon" else "防具"
			var is_equipped_here := (
				(_selected_member_idx < eq_weapons.size() and str(eq_weapons[_selected_member_idx]) == gid)
				or (_selected_member_idx < eq_armors.size() and str(eq_armors[_selected_member_idx]) == gid)
			)
			var card := _make_row_card(is_equipped_here)
			_modal_list_vbox.add_child(card)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			card.add_child(row)

			var info_vbox := VBoxContainer.new()
			info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info_vbox)
			info_vbox.add_child(_make_label(
				"[%s] %s%s" % [slot_label, str(g.get("name", gid)), "  （当前已装备）" if is_equipped_here else ""],
				&"TitleLabel",
				roundi(17.0 * sc),
				COL_BRONZE
			))
			info_vbox.add_child(_make_label(str(g.get("desc", "")), &"HintLabel", roundi(14.5 * sc), COL_INK))

			var cap_gid := gid
			var btn := Button.new()
			btn.theme_type_variation = &"CommandButton"
			btn.focus_mode = Control.FOCUS_NONE
			btn.custom_minimum_size = Vector2(138.0 * sc, 40.0 * sc)
			btn.add_theme_font_size_override("font_size", roundi(14.5 * sc))
			btn.text = "已装备" if is_equipped_here else "为此同伴装备"
			btn.disabled = is_equipped_here
			btn.pressed.connect(func(): _execute_equip_gear(cap_gid, _selected_member_idx))
			row.add_child(btn)
			_qa_buttons["equip_" + gid] = btn
		return

	# Default subtab: consumable items
	var inv: Array = gs.get("inventory") as Array
	for item_var in inv:
		var item: Dictionary = item_var as Dictionary
		var iid := str(item.get("id", ""))
		var cnt := int(item.get("count", 0))
		var h_hp := int(item.get("heal_hp", 0))
		var h_mp := int(item.get("heal_mp", 0))
		var is_usable := (cnt > 0 and (h_hp > 0 or h_mp > 0))

		var card := _make_row_card()
		_modal_list_vbox.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info_vbox)
		info_vbox.add_child(_make_label(
			"%s  ×%d" % [str(item.get("name", iid)), cnt],
			&"TitleLabel",
			roundi(17.0 * sc),
			COL_BRONZE if cnt > 0 else COL_MUTED
		))
		info_vbox.add_child(_make_label(str(item.get("desc", "")), &"HintLabel", roundi(14.5 * sc), COL_INK))

		var cap_iid := iid
		var btn := Button.new()
		btn.theme_type_variation = &"CommandButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(138.0 * sc, 40.0 * sc)
		btn.add_theme_font_size_override("font_size", roundi(14.5 * sc))
		btn.text = "使用道具"
		btn.disabled = not is_usable
		btn.pressed.connect(func(): _execute_use_item(cap_iid, _selected_member_idx))
		row.add_child(btn)
		_qa_buttons["use_" + iid] = btn


# ---------------------------------------------------------------------------
# Action Execution & QA Programmatic Hooks
# ---------------------------------------------------------------------------

func _finalize_action(kind: String, res: Dictionary, ok_sfx: String = "confirm") -> Dictionary:
	var ok := bool(res.get("ok", false))
	var msg := str(res.get("msg", ""))
	_last_feedback_ok = ok
	_last_feedback_msg = msg
	_play_sfx(ok_sfx if ok else "invalid")
	if not msg.is_empty():
		show_toast(msg)
	_refresh_all()
	action_completed.emit(kind, res)
	return res


func _execute_buy_gear(gear_id: String, member_idx: int = -1) -> Dictionary:
	var gs := _get_gs()
	if gs == null:
		return {"ok": false, "msg": "GameState 未就绪"}
	var res: Dictionary = gs.call("buy_and_equip_gear", gear_id, member_idx) as Dictionary
	if bool(res.get("ok", false)) and res.has("member_idx"):
		_selected_member_idx = int(res["member_idx"])
	return _finalize_action("buy_gear", res, "confirm")


func _execute_equip_gear(gear_id: String, member_idx: int = -1) -> Dictionary:
	var gs := _get_gs()
	if gs == null:
		return {"ok": false, "msg": "GameState 未就绪"}
	var res: Dictionary = gs.call("equip_owned_gear", gear_id, member_idx) as Dictionary
	if bool(res.get("ok", false)) and res.has("member_idx"):
		_selected_member_idx = int(res["member_idx"])
	return _finalize_action("equip_gear", res, "confirm")


func _execute_buy_item(item_id: String, qty: int = 1) -> Dictionary:
	var gs := _get_gs()
	if gs == null:
		return {"ok": false, "msg": "GameState 未就绪"}
	var res: Dictionary = gs.call("buy_shop_item", item_id, qty) as Dictionary
	return _finalize_action("buy_item", res, "confirm")


func _execute_use_item(item_id: String, member_idx: int = -1) -> Dictionary:
	var gs := _get_gs()
	if gs == null:
		return {"ok": false, "msg": "GameState 未就绪"}
	var res: Dictionary = gs.call("use_inventory_item", item_id, member_idx) as Dictionary
	return _finalize_action("use_item", res, "heal_chime")


func _execute_synthesize(recipe_id: String) -> Dictionary:
	var gs := _get_gs()
	if gs == null:
		return {"ok": false, "msg": "GameState 未就绪"}
	var res: Dictionary = gs.call("synthesize_recipe", recipe_id) as Dictionary
	return _finalize_action("synthesize", res, "heal_chime")


func _execute_inn_rest() -> Dictionary:
	var gs := _get_gs()
	if gs == null:
		return {"ok": false, "msg": "GameState 未就绪"}
	var res: Dictionary = gs.call("rest_at_inn", 30) as Dictionary
	return _finalize_action("inn_rest", res, "heal_chime")


func _execute_cathedral_bless() -> Dictionary:
	var gs := _get_gs()
	if gs == null:
		return {"ok": false, "msg": "GameState 未就绪"}
	var res: Dictionary = gs.call("bless_at_cathedral") as Dictionary
	return _finalize_action("cathedral_bless", res, "heal_chime")


func _execute_bounty_action(bounty_id: String) -> Dictionary:
	var gs := _get_gs()
	if gs == null:
		return {"ok": false, "msg": "GameState 未就绪"}
	var st: Dictionary = gs.call("get_bounty_status", bounty_id) as Dictionary
	var state_str := str(st.get("state", "available"))
	var res: Dictionary
	if state_str == "available":
		res = gs.call("accept_bounty", bounty_id) as Dictionary
		return _finalize_action("accept_bounty", res, "confirm")
	elif state_str == "ready":
		res = gs.call("complete_bounty", bounty_id) as Dictionary
		return _finalize_action("complete_bounty", res, "level_up")
	elif state_str == "active":
		res = {"ok": false, "msg": "委托【%s】尚未完成（%d/%d）" % [str(st.get("title", bounty_id)), int(st.get("progress", 0)), int(st.get("target", 1))]}
		return _finalize_action("bounty_status", res, "invalid")
	res = {"ok": false, "msg": "委托【%s】已领取过赏金" % str(st.get("title", bounty_id))}
	return _finalize_action("bounty_status", res, "invalid")


# --- QA Programmatic Click Hooks ---

func qa_click_buy_gear(gear_id: String, member_idx: int = -1) -> Dictionary:
	return _execute_buy_gear(gear_id, member_idx)


func qa_click_equip_gear(gear_id: String, member_idx: int = -1) -> Dictionary:
	return _execute_equip_gear(gear_id, member_idx)


func qa_click_buy_item(item_id: String, qty: int = 1) -> Dictionary:
	return _execute_buy_item(item_id, qty)


func qa_click_use_item(item_id: String, member_idx: int = -1) -> Dictionary:
	return _execute_use_item(item_id, member_idx)


func qa_click_synthesize(recipe_id: String) -> Dictionary:
	return _execute_synthesize(recipe_id)


func qa_click_inn_rest() -> Dictionary:
	return _execute_inn_rest()


func qa_click_cathedral_bless() -> Dictionary:
	return _execute_cathedral_bless()


func qa_click_bounty_action(bounty_id: String) -> Dictionary:
	return _execute_bounty_action(bounty_id)


func get_ui_snapshot() -> Dictionary:
	var floor_texts: Array[String] = []
	for lbl in _floor_labels:
		floor_texts.append(lbl)
	return {
		"menu_open": _menu_open,
		"active_service": _active_service,
		"selected_member_idx": _selected_member_idx,
		"mini_gold_text": _mini_gold_lbl.text if _mini_gold_lbl != null else "",
		"mini_aren_text": _mini_aren_lbl.text if _mini_aren_lbl != null else "",
		"floor_visible": _floor_pill_panel.visible if _floor_pill_panel != null else false,
		"floor_labels": floor_texts,
		"floor_active_idx": _floor_active_idx,
		"hud_sub_layer_visible": _hud_sub_layer.visible if _hud_sub_layer != null else false,
		"mini_panel_rect": Rect2(_mini_panel.position, _mini_panel.size) if _mini_panel != null else Rect2(),
		"floor_pill_rect": Rect2(_floor_pill_panel.position, _floor_pill_panel.size) if _floor_pill_panel != null else Rect2(),
		"modal_title": _modal_title_lbl.text if _modal_title_lbl != null else "",
		"modal_gold_text": _modal_gold_lbl.text if _modal_gold_lbl != null else "",
		"last_feedback_msg": _last_feedback_msg,
		"toast_text": _toast_lbl.text if _toast_lbl != null else "",
		"toast_visible": _toast_panel.visible if _toast_panel != null else false,
		"qa_button_keys": _qa_buttons.keys(),
	}
