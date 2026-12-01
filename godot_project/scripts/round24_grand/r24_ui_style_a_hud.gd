extends CanvasLayer
class_name R24UIStyleAHUD

## Round 22 UI Style A (Warm Oak & Parchment Storybook) Complete Town HUD.
## Strictly implements all 7 visual components from ui_style_A.png:
##   1. Top-left area banner scroll with windbell emblem & gentle transition tween
##   2. Top-right circular carved-oak minimap & compass (live layout_spec_r21.json map)
##   3. Lower-center dark-walnut [E] interaction prompt pill with brass ear rivets
##   4. Bottom-center oak & parchment dialogue box with 2D portrait & straddling nameplate
##   5. Middle-left elevator floor selector menu (+24m / +12m / 0m) with amber highlight
##   6. Bottom-right controls help tab (strictly collapsed by default; [H] toggles)
##   7. Bottom-left Gold, Aren HP/MP bars & [B] Bag/Equip button (synced with GameState)

signal elevator_floor_selected(stop_idx: int)
signal elevator_menu_closed()
signal dialogue_advance_requested()
signal bag_requested()
signal controls_help_toggled(expanded: bool)

const H_R24 := preload("res://scripts/round24_grand/r24_layout_helpers.gd")

const TEX_DIR := "res://assets/round22_ui/"
const PORTRAIT_DIR := "res://assets/portraits/"
const SPEC_PRIMARY := "res://data/round21/layout_spec_r21.json"
const SPEC_FALLBACK := "res://../deliverables/round21/blueprints/layout_spec_r21.json"

const FONT_WENKAI_MED_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
const FONT_WENKAI_REG_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_BITTER_BOLD_PATH := "res://assets/fonts/round5_ui/Bitter-Bold.ttf"

const COL_INK_DARK := Color("#332012")
const COL_INK_MUTED := Color("#6B4C32")
const COL_CREAM_TEXT := Color("#FFF6E3")
const COL_CREAM_OUTLINE := Color(0.16, 0.08, 0.03, 0.90)
const COL_DIVIDER := Color("#8C6846")
const COL_GOLD_ACCENT := Color("#D9A84E")

const ELEV_FLOORS := [
	{"stop_idx": 2, "label": "+24m 台地主城"},
	{"stop_idx": 1, "label": "+12m 崖壁中城"},
	{"stop_idx": 0, "label": "0m 河港下城"},
]

const RESIDENT_BADGES := {
	"morris": "镇长",
	"mia": "烘焙",
	"aren": "剑士",
	"baron": "铁卫",
	"lina": "白魔",
	"kai": "游骑",
	"guard_rain": "卫队",
	"merchant_buck": "行商",
	"sailor_owen": "海港",
	"smith_glenn": "铁匠",
	"sister_clara": "圣堂",
	"watcher_harold": "守望",
	"tavern_innkeeper": "掌柜",
	"innkeeper_marta": "掌柜",
	"marta": "掌柜",
	"tavern_patron": "旅人",
	"tavern_bard": "诗人",
	"house04_resident": "居民",
	"narrator": "手账",
}

const HELP_ROWS := [
	["WASD", "移动角色"],
	["Shift / Space", "冲刺 / 跳跃"],
	["右键 / Q·R", "旋转视角"],
	["滚轮", "缩放视野"],
	["E", "对话 · 进门 · 商店"],
	["B", "行囊与装备"],
	["T", "开关移轴景深"],
	["F1 - F4", "艾伦表情"],
	["1 - 5", "快捷切换城层"],
	["H", "展开 / 收起帮助"],
]

var handle_hotkeys_internally: bool = true

var _hud_visible: bool = true
var _showcase_preview: bool = false
var _controls_expanded: bool = false
var _elev_open: bool = false
var _elev_current_stop: int = 2
var _elev_focus_row: int = 0
var _dlg_open: bool = false
var _dlg_opened_frame: int = -1
var _prompt_open: bool = false
var _in_interior: bool = false
var _interior_title: String = ""
var _current_area_key: String = ""
var _resident_hide_timer: float = 0.0
var _resident_pages: Array[String] = []
var _resident_page_idx: int = 0
var _resident_page_npc_id: String = ""
var _resident_page_name: String = ""
var _npc_poll_accum: float = 0.0

var _player_pos: Vector3 = Vector3(-4.5, 24.0, 2.5)
var _player_yaw_deg: float = 0.0
var _cam_yaw_deg: float = 0.0

var _tex_cache: Dictionary = {}
var _portrait_cache: Dictionary = {}
var _font_ui: Font = null
var _font_body: Font = null
var _font_num: Font = null

var _spec: Dictionary = {}
var _map_decks: Array[Dictionary] = []
var _map_bridges: Array[Dictionary] = []
var _map_stairs: Array[Dictionary] = []
var _map_buildings: Array[Dictionary] = []
var _map_doors: Array[Dictionary] = []
var _map_shops: Array[Dictionary] = []
var _map_npcs_static: Array[Dictionary] = []
var _map_npcs_live: Array[Dictionary] = []
var _fountain_xz: Vector2 = Vector2(0.0, -4.0)
var _windmill_xz: Vector2 = Vector2(0.0, -36.0)
var _elevator_xz: Vector2 = Vector2(34.0, 12.0)

var _player_ctrl_ref: Node = null
var _interaction_mgr_ref: Node = null
var _links_builder_ref: Node = null
var _shop_ui_ref: Node = null
var _dialogue_runner_ref: Node = null

var _stats_override_active: bool = false
var _stats_override: Dictionary = {"gold": 320, "hp": 180, "max_hp": 180, "mp": 45, "max_mp": 45, "name": "艾伦"}

# Root & UI nodes
var _root: Control = null

# 1. Area banner
var _banner_panel: PanelContainer = null
var _banner_hbox: HBoxContainer = null
var _banner_bell: TextureRect = null
var _banner_lbl: Label = null
var _banner_tween: Tween = null
var _banner_target_pos: Vector2 = Vector2(26.0, 22.0)

# 2. Minimap & compass
var _minimap_wrap: Control = null
var _minimap_canvas: _MinimapDrawControl = null
var _minimap_bezel: TextureRect = null

# 3. Interaction prompt
var _prompt_panel: PanelContainer = null
var _prompt_lbl: Label = null

# 4. Dialogue box
var _dlg_wrap: Control = null
var _dlg_card: PanelContainer = null
var _dlg_body_vbox: VBoxContainer = null
var _dlg_body_lbl: Label = null
var _dlg_hint_lbl: Label = null
var _dlg_portrait_frame: PanelContainer = null
var _dlg_portrait_clip: Control = null
var _dlg_portrait_rect: TextureRect = null
var _dlg_emblem_wrap: CenterContainer = null
var _dlg_emblem_vbox: VBoxContainer = null
var _dlg_emblem_icon: TextureRect = null
var _dlg_emblem_lbl: Label = null
var _dlg_nameplate: PanelContainer = null
var _dlg_name_lbl: Label = null

# 5. Elevator menu
var _elev_panel: PanelContainer = null
var _elev_vbox: VBoxContainer = null
var _elev_title_lbl: Label = null
var _elev_sep: ColorRect = null
var _elev_rows: Array[Dictionary] = []

# 6. Controls help
var _help_collapsed_btn: Button = null
var _help_expanded_panel: PanelContainer = null
var _help_header_btn: Button = null
var _help_rows_margin: MarginContainer = null
var _help_rows_vbox: VBoxContainer = null
var _help_row_pairs: Array[Dictionary] = []

# 7. Gold & HP/MP + Bag
var _status_panel: PanelContainer = null
var _status_vbox: VBoxContainer = null
var _gold_icon: TextureRect = null
var _gold_lbl: Label = null
var _hero_lbl: Label = null
var _hp_row_margin: MarginContainer = null
var _hp_tag_lbl: Label = null
var _hp_bar: ProgressBar = null
var _hp_val_lbl: Label = null
var _mp_row_margin: MarginContainer = null
var _mp_tag_lbl: Label = null
var _mp_bar: ProgressBar = null
var _mp_val_lbl: Label = null
var _bag_btn: Button = null

# Dynamic StyleBox caches for scale-safe updates
var _sb_banner: StyleBoxTexture = null
var _sb_oak_panel: StyleBoxTexture = null
var _sb_dlg_card: StyleBoxTexture = null
var _sb_help_card: StyleBoxTexture = null
var _sb_portrait: StyleBoxTexture = null
var _sb_walnut_ears: StyleBoxTexture = null
var _sb_walnut_tab: StyleBoxTexture = null
var _sb_walnut_tab_hover: StyleBoxTexture = null
var _sb_walnut_tab_pressed: StyleBoxTexture = null
var _sb_elev_active: StyleBoxTexture = null
var _sb_elev_hover: StyleBoxFlat = null
var _sb_elev_idle: StyleBoxEmpty = null
var _sb_bar_track: StyleBoxTexture = null
var _sb_bar_hp: StyleBoxTexture = null
var _sb_bar_mp: StyleBoxTexture = null


class _MinimapDrawControl extends Control:
	var hud: R24UIStyleAHUD = null

	func _draw() -> void:
		if hud != null:
			hud._draw_minimap_contents(self)


func _init() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_init_fonts()
	_load_layout_spec()
	_build_ui()
	_connect_gamestate()
	_apply_layout()
	refresh_party_stats()
	_sync_component_visibility()

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_layout):
		vp.size_changed.connect(_apply_layout)


func _process(delta: float) -> void:
	if _resident_hide_timer > 0.0 and not _showcase_preview:
		_resident_hide_timer -= delta
		if _resident_hide_timer <= 0.0:
			_resident_hide_timer = 0.0
			hide_dialogue()

	if _showcase_preview:
		return

	_poll_bound_town_refs(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _hud_visible or _showcase_preview:
		return
	if not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var kc := kev.keycode

	if _elev_open:
		if kc == KEY_UP or kc == KEY_W:
			_move_elevator_focus(-1)
			get_viewport().set_input_as_handled()
		elif kc == KEY_DOWN or kc == KEY_S:
			_move_elevator_focus(1)
			get_viewport().set_input_as_handled()
		elif kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE or kc == KEY_E:
			var chosen_stop := int(ELEV_FLOORS[_elev_focus_row]["stop_idx"])
			_confirm_elevator_stop(chosen_stop)
			get_viewport().set_input_as_handled()
		elif kc == KEY_1:
			_confirm_elevator_stop(0)
			get_viewport().set_input_as_handled()
		elif kc == KEY_2:
			_confirm_elevator_stop(1)
			get_viewport().set_input_as_handled()
		elif kc == KEY_3:
			_confirm_elevator_stop(2)
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE:
			close_elevator_menu()
			elevator_menu_closed.emit()
			get_viewport().set_input_as_handled()
		return

	if _dlg_open:
		var runner_active := (
			_dialogue_runner_ref != null
			and is_instance_valid(_dialogue_runner_ref)
			and _dialogue_runner_ref.has_method("is_active")
			and bool(_dialogue_runner_ref.call("is_active"))
		)
		if not runner_active and Engine.get_process_frames() != _dlg_opened_frame:
			if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				advance_resident_dialogue()
				get_viewport().set_input_as_handled()
			elif kc == KEY_ESCAPE:
				_resident_pages.clear()
				hide_dialogue()
				get_viewport().set_input_as_handled()
		return

	if not handle_hotkeys_internally:
		return

	if kc == KEY_H:
		var shop_open := _shop_ui_ref != null and is_instance_valid(_shop_ui_ref) and _shop_ui_ref.has_method("is_menu_open") and bool(_shop_ui_ref.call("is_menu_open"))
		if not shop_open:
			toggle_controls_help()
			get_viewport().set_input_as_handled()
	elif kc == KEY_B:
		_trigger_bag_request()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Public Integration API
# ---------------------------------------------------------------------------
func set_hud_visible(vis: bool) -> void:
	_hud_visible = vis
	visible = vis
	if _root != null:
		_root.visible = vis
	_sync_component_visibility()


func is_hud_visible() -> bool:
	return _hud_visible


func set_showcase_preview(enabled: bool) -> void:
	_showcase_preview = enabled
	_resident_hide_timer = 0.0
	if enabled:
		_hud_visible = true
		visible = true
		if _root != null:
			_root.visible = true
		_controls_expanded = false
		_elev_open = true
		_elev_current_stop = 2
		_elev_focus_row = 0
		_refresh_elevator_rows()
		show_area_banner("晨风镇 · 黄金主广场  +24m", false)
		show_interact_prompt("[E] 对话 / 调查")
		show_dialogue(
			"镇长 莫里斯",
			"morris",
			1,
			"欢迎来到晨风镇，今天广场的风真暖和！\n想游览上下城区，乘升降梯就能轻松直达。",
			"按 [E / 空格] 继续"
		)
		set_party_stats_override(320, 180, 180, 45, 45, "艾伦")
		_player_pos = Vector3(-1.5, 24.0, 2.2)
		_player_yaw_deg = 165.0
		_in_interior = false
		if _minimap_canvas != null:
			_minimap_canvas.queue_redraw()
		_layout_dialogue_and_prompt.call_deferred()
	else:
		clear_party_stats_override()
		_elev_open = false
		_dlg_open = false
		_prompt_open = false
		_controls_expanded = false
		_sync_component_visibility()
		_apply_layout()


func set_showcase_all_mode(enabled: bool) -> void:
	set_showcase_preview(enabled)


func is_showcase_preview() -> bool:
	return _showcase_preview


func show_area_banner(area_text: String, animate: bool = true) -> void:
	if _banner_lbl == null or _banner_panel == null:
		return
	var changed := (_banner_lbl.text != area_text)
	_banner_lbl.text = area_text
	_banner_panel.reset_size()
	if animate and changed and is_inside_tree():
		_play_banner_slide_tween()


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	_in_interior = in_interior
	_interior_title = interior_title
	var key := ""
	var display := ""
	if in_interior or world_pos.y < -20.0:
		var clean_title := interior_title if not interior_title.is_empty() else "室内场景"
		var prefix := "" if clean_title.begins_with("晨风镇") else "晨风镇 · "
		if floor_tag.is_empty():
			key = "int_%s" % clean_title
			display = "%s%s" % [prefix, clean_title]
		else:
			key = "int_%s_%s" % [clean_title, floor_tag]
			display = "%s%s %s" % [prefix, clean_title, floor_tag]
	elif world_pos.y < 6.0:
		key = "0m"
		display = "晨风镇 · 河港下城  0m"
	elif world_pos.y < 18.0:
		key = "+12m"
		display = "晨风镇 · 崖壁中城  +12m"
	elif world_pos.y < 30.0:
		key = "+24m"
		display = "晨风镇 · 黄金主广场  +24m"
	elif world_pos.y < 41.0:
		key = "+34m"
		display = "晨风镇 · 圣堂高台  +34m"
	else:
		key = "+46m"
		display = "晨风镇 · 巨风车顶层  +46m"

	if key != _current_area_key:
		var should_anim := not _current_area_key.is_empty()
		_current_area_key = key
		show_area_banner(display, should_anim)


func update_player_pose(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float = 0.0,
	in_interior: bool = false
) -> void:
	var changed := (
		world_pos.distance_squared_to(_player_pos) > 0.0004
		or absf(player_yaw_deg - _player_yaw_deg) > 0.1
		or in_interior != _in_interior
	)
	_player_pos = world_pos
	_player_yaw_deg = player_yaw_deg
	_cam_yaw_deg = cam_yaw_deg
	_in_interior = in_interior
	if changed and _minimap_canvas != null:
		_minimap_canvas.queue_redraw()


func set_npc_markers(npcs: Array) -> void:
	_map_npcs_live.clear()
	for nr in npcs:
		if not (nr is Dictionary):
			continue
		var nd := nr as Dictionary
		var body_v: Variant = nd.get("body", null)
		var pos := Vector3.ZERO
		if body_v is Node3D and is_instance_valid(body_v):
			pos = (body_v as Node3D).global_position
		else:
			pos = Vector3(float(nd.get("x", 0.0)), float(nd.get("y", 24.0)), float(nd.get("z", 0.0)))
		_map_npcs_live.append({
			"id": str(nd.get("id", "npc")),
			"name": str(nd.get("name", "")),
			"tier": str(nd.get("tier", "+24m")),
			"x": pos.x,
			"y": pos.y,
			"z": pos.z,
		})
	if _minimap_canvas != null:
		_minimap_canvas.queue_redraw()


func set_active_town_refs(
	player_ctrl: Node,
	interaction_mgr: Node = null,
	links_builder: Node = null,
	shop_ui: Node = null
) -> void:
	_player_ctrl_ref = player_ctrl
	_interaction_mgr_ref = interaction_mgr
	_links_builder_ref = links_builder
	_shop_ui_ref = shop_ui
	if interaction_mgr != null and interaction_mgr.get("dialogue_runner") != null:
		bind_dialogue_runner(interaction_mgr.get("dialogue_runner") as Node)
	_poll_bound_town_refs()


func show_interact_prompt(label_text: String) -> void:
	if _prompt_lbl == null or _prompt_panel == null:
		return
	var clean := label_text.strip_edges()
	if clean.is_empty():
		hide_interact_prompt()
		return
	if _prompt_open and _prompt_lbl.text == clean:
		return
	_prompt_lbl.text = clean
	_prompt_open = true
	_sync_component_visibility()
	_layout_prompt_position()


func hide_interact_prompt() -> void:
	if not _prompt_open:
		return
	_prompt_open = false
	_sync_component_visibility()


func is_interact_prompt_visible() -> bool:
	return _prompt_open


func show_dialogue(
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	text: String,
	page_hint: String = ""
) -> void:
	if _dlg_wrap == null:
		return
	_resident_hide_timer = 0.0
	_dlg_open = true
	_dlg_opened_frame = Engine.get_process_frames()

	var clean_name := speaker_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "晨风镇居民"
	_dlg_name_lbl.text = clean_name
	_dlg_body_lbl.text = text
	_dlg_hint_lbl.text = page_hint
	_dlg_hint_lbl.visible = not page_hint.is_empty()

	var ptex := _resolve_portrait_texture(portrait_id, expr_idx)
	if ptex != null:
		_dlg_portrait_rect.texture = ptex
		_dlg_portrait_rect.visible = true
		_dlg_emblem_wrap.visible = false
	else:
		_dlg_portrait_rect.visible = false
		_dlg_emblem_wrap.visible = true
		var badge := str(RESIDENT_BADGES.get(portrait_id, "居民"))
		_dlg_emblem_lbl.text = badge

	_sync_component_visibility()
	_layout_dialogue_and_prompt()
	_layout_dialogue_and_prompt.call_deferred()


func hide_dialogue() -> void:
	_dlg_open = false
	_resident_hide_timer = 0.0
	_resident_pages.clear()
	_resident_page_idx = 0
	_sync_component_visibility()
	_layout_prompt_position()


func is_dialogue_visible() -> bool:
	return _dlg_open


func show_resident_dialogue(
	npc_id: String,
	speaker_name: String,
	text: String,
	auto_hide_sec: float = 3.2
) -> void:
	_resident_pages.clear()
	_resident_page_idx = 0
	show_dialogue(speaker_name, npc_id, 0, text, "按 [E / 空格] 关闭" if auto_hide_sec <= 0.0 else "")
	_resident_hide_timer = maxf(0.0, auto_hide_sec)


func show_resident_dialogue_pages(
	npc_id: String,
	speaker_name: String,
	pages: Array,
	auto_hide_sec: float = 0.0
) -> void:
	_resident_pages.clear()
	for p in pages:
		var s := str(p).strip_edges()
		if not s.is_empty():
			_resident_pages.append(s)
	if _resident_pages.is_empty():
		return
	_resident_page_idx = 0
	_resident_page_npc_id = npc_id
	_resident_page_name = speaker_name
	var hint := "按 [E / 空格] 继续" if _resident_pages.size() > 1 else ("按 [E / 空格] 关闭" if auto_hide_sec <= 0.0 else "")
	show_dialogue(speaker_name, npc_id, 0, _resident_pages[0], hint)
	_resident_hide_timer = maxf(0.0, auto_hide_sec) if _resident_pages.size() <= 1 else 0.0


func advance_resident_dialogue() -> void:
	if _resident_page_idx + 1 < _resident_pages.size():
		_resident_page_idx += 1
		var is_last := (_resident_page_idx + 1 >= _resident_pages.size())
		var hint := "按 [E / 空格] 关闭" if is_last else "按 [E / 空格] 继续"
		show_dialogue(_resident_page_name, _resident_page_npc_id, 0, _resident_pages[_resident_page_idx], hint)
	else:
		hide_dialogue()


func get_bottom_right_reserved_height() -> float:
	if not visible or not _hud_visible or _showcase_preview:
		return 0.0
	var vp := _get_viewport_size_safe()
	var s := _scale_factor(vp)
	var margin := roundf(24.0 * s)
	if _controls_expanded and _help_expanded_panel != null and _help_expanded_panel.visible:
		return _help_expanded_panel.size.y + margin
	if _help_collapsed_btn != null and _help_collapsed_btn.visible:
		return _help_collapsed_btn.size.y + margin
	return 0.0


func bind_dialogue_runner(runner: Node) -> void:
	if _dialogue_runner_ref == runner:
		return
	if _dialogue_runner_ref != null and is_instance_valid(_dialogue_runner_ref):
		if _dialogue_runner_ref.has_signal("node_displayed") and _dialogue_runner_ref.is_connected("node_displayed", Callable(self, "_on_runner_node_displayed")):
			_dialogue_runner_ref.disconnect("node_displayed", Callable(self, "_on_runner_node_displayed"))
		for sig_name in ["scene_completed", "paused_at_stop_node", "battle_triggered"]:
			if _dialogue_runner_ref.has_signal(sig_name) and _dialogue_runner_ref.is_connected(sig_name, Callable(self, "_on_runner_ended")):
				_dialogue_runner_ref.disconnect(sig_name, Callable(self, "_on_runner_ended"))
	_dialogue_runner_ref = runner
	if runner != null and is_instance_valid(runner):
		if runner.has_signal("node_displayed") and not runner.is_connected("node_displayed", Callable(self, "_on_runner_node_displayed")):
			runner.connect("node_displayed", Callable(self, "_on_runner_node_displayed"))
		for sig_name in ["scene_completed", "paused_at_stop_node", "battle_triggered"]:
			if runner.has_signal(sig_name) and not runner.is_connected(sig_name, Callable(self, "_on_runner_ended")):
				runner.connect(sig_name, Callable(self, "_on_runner_ended"))


func open_elevator_menu(current_stop_idx: int = 2) -> void:
	_elev_current_stop = clampi(current_stop_idx, 0, 2)
	_elev_focus_row = _row_index_for_stop(_elev_current_stop)
	_elev_open = true
	_refresh_elevator_rows()
	_sync_component_visibility()


func close_elevator_menu() -> void:
	_elev_open = false
	_sync_component_visibility()


func is_elevator_menu_open() -> bool:
	return _elev_open


func set_elevator_current_stop(stop_idx: int) -> void:
	_elev_current_stop = clampi(stop_idx, 0, 2)
	_refresh_elevator_rows()


func set_controls_help_expanded(expanded: bool) -> void:
	if _controls_expanded == expanded:
		return
	_controls_expanded = expanded
	_sync_component_visibility()
	controls_help_toggled.emit(_controls_expanded)


func toggle_controls_help() -> void:
	set_controls_help_expanded(not _controls_expanded)


func is_controls_help_expanded() -> bool:
	return _controls_expanded


func show_toast(msg: String, duration_sec: float = 2.6) -> void:
	if _shop_ui_ref != null and is_instance_valid(_shop_ui_ref) and _shop_ui_ref.has_method("show_toast"):
		if _shop_ui_ref is CanvasLayer:
			(_shop_ui_ref as CanvasLayer).visible = true
		_shop_ui_ref.call("show_toast", msg, duration_sec)


func refresh_party_stats() -> void:
	var gold_val := 320
	var hp_val := 180
	var max_hp_val := 180
	var mp_val := 45
	var max_mp_val := 45
	var hero_name := "艾伦"

	if _stats_override_active:
		gold_val = int(_stats_override.get("gold", 320))
		hp_val = int(_stats_override.get("hp", 180))
		max_hp_val = maxi(1, int(_stats_override.get("max_hp", 180)))
		mp_val = int(_stats_override.get("mp", 45))
		max_mp_val = maxi(1, int(_stats_override.get("max_mp", 45)))
		hero_name = str(_stats_override.get("name", "艾伦"))
	else:
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			if gs.get("gold") != null:
				gold_val = int(gs.get("gold"))
			var party_v: Variant = gs.get("party")
			if party_v is Array and not (party_v as Array).is_empty():
				var chosen: Dictionary = {}
				for m_v in (party_v as Array):
					if m_v is Dictionary and str((m_v as Dictionary).get("id", "")) == "aren":
						chosen = m_v as Dictionary
						break
				if chosen.is_empty() and (party_v as Array)[0] is Dictionary:
					chosen = (party_v as Array)[0] as Dictionary
				if not chosen.is_empty():
					hero_name = str(chosen.get("name", "艾伦"))
					hp_val = int(chosen.get("hp", 180))
					max_hp_val = maxi(1, int(chosen.get("max_hp", 180)))
					mp_val = int(chosen.get("mp", 45))
					max_mp_val = maxi(1, int(chosen.get("max_mp", 45)))

	if _gold_lbl != null:
		_gold_lbl.text = "%dG" % gold_val
	if _hero_lbl != null:
		_hero_lbl.text = hero_name
	if _hp_bar != null:
		_hp_bar.max_value = float(max_hp_val)
		_hp_bar.value = clampf(float(hp_val), 0.0, float(max_hp_val))
	if _hp_val_lbl != null:
		_hp_val_lbl.text = "%d/%d" % [hp_val, max_hp_val]
	if _mp_bar != null:
		_mp_bar.max_value = float(max_mp_val)
		_mp_bar.value = clampf(float(mp_val), 0.0, float(max_mp_val))
	if _mp_val_lbl != null:
		_mp_val_lbl.text = "%d/%d" % [mp_val, max_mp_val]


func set_party_stats_override(
	gold_val: int,
	hp: int,
	max_hp: int,
	mp: int,
	max_mp: int,
	hero_name: String = "艾伦"
) -> void:
	_stats_override_active = true
	_stats_override = {
		"gold": gold_val,
		"hp": hp,
		"max_hp": maxi(1, max_hp),
		"mp": mp,
		"max_mp": maxi(1, max_mp),
		"name": hero_name,
	}
	refresh_party_stats()


func clear_party_stats_override() -> void:
	_stats_override_active = false
	refresh_party_stats()


# ---------------------------------------------------------------------------
# Internal Setup & Resource Loading
# ---------------------------------------------------------------------------
func _init_fonts() -> void:
	var wk_med := _load_font(FONT_WENKAI_MED_PATH)
	var wk_reg := _load_font(FONT_WENKAI_REG_PATH)
	var bt_bold := _load_font(FONT_BITTER_BOLD_PATH)

	if wk_med != null:
		var fv_ui := FontVariation.new()
		fv_ui.base_font = wk_med
		if wk_reg != null:
			fv_ui.fallbacks = [wk_reg]
		_font_ui = fv_ui
	else:
		_font_ui = wk_reg

	if wk_reg != null:
		var fv_body := FontVariation.new()
		fv_body.base_font = wk_reg
		if wk_med != null:
			fv_body.fallbacks = [wk_med]
		_font_body = fv_body
	else:
		_font_body = _font_ui

	if bt_bold != null:
		var fv_num := FontVariation.new()
		fv_num.base_font = bt_bold
		fv_num.opentype_features = {"tnum": 1}
		var fbs: Array[Font] = []
		if wk_med != null:
			fbs.append(wk_med)
		elif wk_reg != null:
			fbs.append(wk_reg)
		if not fbs.is_empty():
			fv_num.fallbacks = fbs
		_font_num = fv_num
	else:
		_font_num = _font_ui


func _load_font(res_path: String) -> FontFile:
	if ResourceLoader.exists(res_path):
		var f := ResourceLoader.load(res_path) as FontFile
		if f != null:
			return f
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var ff := FontFile.new()
		if ff.load_dynamic_font(abs_p) == OK:
			return ff
	return null


func _load_ui_texture(fname: String) -> Texture2D:
	if _tex_cache.has(fname):
		return _tex_cache[fname] as Texture2D
	var res_path := TEX_DIR + fname
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[fname] = tex
	return tex


func _resolve_portrait_texture(portrait_id: String, expr_idx: int) -> Texture2D:
	var pid := portrait_id.strip_edges().to_lower()
	if pid.is_empty() or pid == "narrator":
		return null
	var candidates: Array[String] = [
		"%s_%d.png" % [pid, expr_idx],
		"%s_0.png" % pid,
	]
	for cname: String in candidates:
		if _portrait_cache.has(cname):
			return _portrait_cache[cname] as Texture2D
		var res_p: String = PORTRAIT_DIR + cname
		var tex: Texture2D = null
		if ResourceLoader.exists(res_p):
			tex = ResourceLoader.load(res_p) as Texture2D
		if tex == null:
			var abs_p := ProjectSettings.globalize_path(res_p)
			if FileAccess.file_exists(abs_p):
				var img := Image.load_from_file(abs_p)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		if tex != null:
			_portrait_cache[cname] = tex
			return tex
	return null


func _make_9p_style(
	fname: String,
	ml: float,
	mt: float,
	mr: float,
	mb: float,
	cl: float,
	ct: float,
	cr: float,
	cb: float
) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _load_ui_texture(fname)
	sb.texture_margin_left = ml
	sb.texture_margin_top = mt
	sb.texture_margin_right = mr
	sb.texture_margin_bottom = mb
	sb.content_margin_left = cl
	sb.content_margin_top = ct
	sb.content_margin_right = cr
	sb.content_margin_bottom = cb
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.draw_center = true
	return sb


func _load_layout_spec() -> void:
	var loaded := H_R24.load_layout_spec()
	if not loaded.is_empty():
		_spec = loaded
		_parse_spec_for_minimap()
		return
	var raw := ""
	for cand in [SPEC_PRIMARY, SPEC_FALLBACK]:
		var abs_p := ProjectSettings.globalize_path(cand)
		if FileAccess.file_exists(abs_p):
			raw = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(cand):
			raw = FileAccess.get_file_as_string(cand)
		if not raw.is_empty():
			break
	if raw.is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	_spec = parsed as Dictionary
	H_R24._apply_r24_grand_tavern_overrides(_spec)
	_parse_spec_for_minimap()


func _parse_spec_for_minimap() -> void:
	_map_decks.clear()
	_map_bridges.clear()
	_map_stairs.clear()
	_map_buildings.clear()
	_map_doors.clear()
	_map_shops.clear()
	_map_npcs_static.clear()

	var lms := _spec.get("landmarks", {}) as Dictionary
	var fnt := lms.get("fountain", {}) as Dictionary
	if not fnt.is_empty():
		_fountain_xz = Vector2(float(fnt.get("x", 0.0)), float(fnt.get("z", -4.0)))
	var wm := lms.get("giant_windmill", {}) as Dictionary
	if not wm.is_empty():
		_windmill_xz = Vector2(float(wm.get("base_x", 0.0)), float(wm.get("base_z", -36.0)))

	var tiers := _spec.get("tiers", {}) as Dictionary
	for tier_key in ["0m", "+12m", "+24m", "+34m", "+46m"]:
		var td := tiers.get(tier_key, {}) as Dictionary
		for dk_v in (td.get("walkable_decks", []) as Array):
			if dk_v is Dictionary:
				var dk := (dk_v as Dictionary).duplicate()
				dk["tier"] = tier_key
				_map_decks.append(dk)

	var conns := _spec.get("connections", {}) as Dictionary
	var elev := conns.get("elevator", {}) as Dictionary
	if not elev.is_empty():
		_elevator_xz = Vector2(float(elev.get("shaft_x", 34.0)), float(elev.get("shaft_z", 12.0)))
	for br_v in (conns.get("bridges", []) as Array):
		if br_v is Dictionary:
			_map_bridges.append(br_v as Dictionary)
	for st_v in (conns.get("stairs", []) as Array):
		if st_v is Dictionary:
			_map_stairs.append(st_v as Dictionary)
	for ex_v in (conns.get("extra_landings", []) as Array):
		if ex_v is Dictionary:
			var ex := (ex_v as Dictionary).duplicate()
			ex["tier"] = str(ex.get("owner_tier", "0m"))
			_map_decks.append(ex)

	for b_v in (_spec.get("buildings", []) as Array):
		if b_v is Dictionary:
			_map_buildings.append(b_v as Dictionary)

	var inter := _spec.get("interactions", {}) as Dictionary
	for dr_v in (inter.get("doors", []) as Array):
		if dr_v is Dictionary:
			_map_doors.append(dr_v as Dictionary)
	for sh_v in (inter.get("shops", []) as Array):
		if sh_v is Dictionary:
			_map_shops.append(sh_v as Dictionary)
	for np_v in (inter.get("npcs", []) as Array):
		if np_v is Dictionary:
			_map_npcs_static.append(np_v as Dictionary)


func _connect_gamestate() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("state_changed"):
		if not gs.is_connected("state_changed", Callable(self, "_on_gamestate_changed")):
			gs.connect("state_changed", Callable(self, "_on_gamestate_changed"))


func _on_gamestate_changed() -> void:
	if not _stats_override_active:
		refresh_party_stats()


# ---------------------------------------------------------------------------
# UI Construction (7 Storybook Components)
# ---------------------------------------------------------------------------
func _build_ui() -> void:
	if _root != null:
		return

	_root = Control.new()
	_root.name = "StyleAHUDRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_sb_banner = _make_9p_style("parchment_banner_scroll.png", 76.0, 24.0, 76.0, 26.0, 78.0, 12.0, 78.0, 26.0)
	_sb_oak_panel = _make_9p_style("oak_parchment_panel_9p.png", 36.0, 36.0, 36.0, 36.0, 34.0, 30.0, 34.0, 30.0)
	_sb_dlg_card = _sb_oak_panel.duplicate() as StyleBoxTexture
	_sb_help_card = _sb_oak_panel.duplicate() as StyleBoxTexture
	_sb_portrait = _make_9p_style("oak_portrait_frame_9p.png", 40.0, 40.0, 40.0, 40.0, 24.0, 24.0, 24.0, 24.0)
	_sb_walnut_ears = _make_9p_style("walnut_pill_ears_9p.png", 46.0, 20.0, 46.0, 20.0, 40.0, 9.0, 40.0, 11.0)
	_sb_walnut_tab = _make_9p_style("walnut_tab_folded_9p.png", 30.0, 22.0, 24.0, 20.0, 30.0, 10.0, 22.0, 12.0)
	_sb_walnut_tab_hover = _sb_walnut_tab.duplicate() as StyleBoxTexture
	_sb_walnut_tab_hover.modulate_color = Color(1.10, 1.06, 1.00, 1.0)
	_sb_walnut_tab_pressed = _sb_walnut_tab.duplicate() as StyleBoxTexture
	_sb_walnut_tab_pressed.modulate_color = Color(0.86, 0.82, 0.76, 1.0)
	_sb_elev_active = _make_9p_style("elevator_row_active_9p.png", 18.0, 14.0, 18.0, 14.0, 14.0, 6.0, 14.0, 8.0)

	_sb_elev_hover = StyleBoxFlat.new()
	_sb_elev_hover.bg_color = Color(0.89, 0.78, 0.56, 0.35)
	_sb_elev_hover.set_corner_radius_all(8)
	_sb_elev_hover.set_content_margin_all(6)

	_sb_elev_idle = StyleBoxEmpty.new()
	_sb_elev_idle.content_margin_left = 14.0
	_sb_elev_idle.content_margin_right = 14.0
	_sb_elev_idle.content_margin_top = 6.0
	_sb_elev_idle.content_margin_bottom = 8.0

	_sb_bar_track = _make_9p_style("bar_track_9p.png", 12.0, 9.0, 12.0, 9.0, 3.0, 3.0, 3.0, 3.0)
	_sb_bar_hp = _make_9p_style("bar_hp_fill_9p.png", 8.0, 8.0, 8.0, 8.0, 0.0, 0.0, 0.0, 0.0)
	_sb_bar_mp = _make_9p_style("bar_mp_fill_9p.png", 8.0, 8.0, 8.0, 8.0, 0.0, 0.0, 0.0, 0.0)

	_build_area_banner()
	_build_minimap()
	_build_elevator_menu()
	_build_dialogue_box()
	_build_interact_prompt()
	_build_controls_help()
	_build_status_panel()


func _style_label(lbl: Label, font_res: Font, fsize: int, col: Color, with_dark_outline: bool = false) -> void:
	if font_res != null:
		lbl.add_theme_font_override("font", font_res)
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	if with_dark_outline:
		lbl.add_theme_color_override("font_outline_color", COL_CREAM_OUTLINE)
		lbl.add_theme_constant_override("outline_size", 3)


func _build_area_banner() -> void:
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "AreaBannerScroll"
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_theme_stylebox_override("panel", _sb_banner)
	_root.add_child(_banner_panel)

	_banner_hbox = HBoxContainer.new()
	_banner_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(_banner_hbox)

	_banner_bell = TextureRect.new()
	_banner_bell.texture = _load_ui_texture("icon_windbell.png")
	_banner_bell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_bell.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_banner_bell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_banner_bell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_hbox.add_child(_banner_bell)

	_banner_lbl = Label.new()
	_banner_lbl.text = "晨风镇 · 黄金主广场  +24m"
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_hbox.add_child(_banner_lbl)


func _build_minimap() -> void:
	_minimap_wrap = Control.new()
	_minimap_wrap.name = "CircularOakMinimap"
	_minimap_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_minimap_wrap)

	_minimap_canvas = _MinimapDrawControl.new()
	_minimap_canvas.name = "MinimapLiveCanvas"
	_minimap_canvas.hud = self
	_minimap_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_minimap_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_wrap.add_child(_minimap_canvas)

	_minimap_bezel = TextureRect.new()
	_minimap_bezel.name = "MinimapOakBezel"
	_minimap_bezel.texture = _load_ui_texture("minimap_oak_bezel.png")
	_minimap_bezel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_minimap_bezel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_minimap_bezel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_minimap_bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_wrap.add_child(_minimap_bezel)


func _build_elevator_menu() -> void:
	_elev_panel = PanelContainer.new()
	_elev_panel.name = "ElevatorFloorMenu"
	_elev_panel.visible = false
	_elev_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_elev_panel.add_theme_stylebox_override("panel", _sb_oak_panel)
	_root.add_child(_elev_panel)

	_elev_vbox = VBoxContainer.new()
	_elev_vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	_elev_panel.add_child(_elev_vbox)

	_elev_title_lbl = Label.new()
	_elev_title_lbl.text = "升降梯楼层"
	_elev_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_elev_vbox.add_child(_elev_title_lbl)

	_elev_sep = ColorRect.new()
	_elev_sep.color = Color(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, 0.55)
	_elev_sep.custom_minimum_size = Vector2(0.0, 2.0)
	_elev_vbox.add_child(_elev_sep)

	_elev_rows.clear()
	for r_idx in range(ELEV_FLOORS.size()):
		var fdata := ELEV_FLOORS[r_idx] as Dictionary
		var stop_idx := int(fdata["stop_idx"])

		var row_btn := Button.new()
		row_btn.flat = false
		row_btn.focus_mode = Control.FOCUS_NONE
		row_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row_btn.add_theme_stylebox_override("normal", _sb_elev_idle)
		row_btn.add_theme_stylebox_override("hover", _sb_elev_hover)
		row_btn.add_theme_stylebox_override("pressed", _sb_elev_active)

		var row_hb := HBoxContainer.new()
		row_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
		row_btn.add_child(row_hb)
		row_hb.set_anchors_preset(Control.PRESET_FULL_RECT)

		var bell := TextureRect.new()
		bell.texture = _load_ui_texture("icon_windbell.png")
		bell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bell.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(bell)

		var lbl := Label.new()
		lbl.text = str(fdata["label"])
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(lbl)

		var captured_idx := r_idx
		var captured_stop := stop_idx
		row_btn.pressed.connect(func(): _confirm_elevator_stop(captured_stop))
		row_btn.mouse_entered.connect(func():
			_elev_focus_row = captured_idx
			_refresh_elevator_rows()
		)

		_elev_vbox.add_child(row_btn)
		_elev_rows.append({
			"btn": row_btn,
			"hbox": row_hb,
			"bell": bell,
			"lbl": lbl,
			"stop_idx": stop_idx,
			"base_label": str(fdata["label"]),
		})


func _build_interact_prompt() -> void:
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractionPromptPill"
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_theme_stylebox_override("panel", _sb_walnut_ears)
	_root.add_child(_prompt_panel)

	_prompt_lbl = Label.new()
	_prompt_lbl.text = "[E] 对话 / 调查"
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(_prompt_lbl)


func _build_dialogue_box() -> void:
	_dlg_wrap = Control.new()
	_dlg_wrap.name = "BottomDialogueWrap"
	_dlg_wrap.visible = false
	_dlg_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dlg_wrap)

	_dlg_card = PanelContainer.new()
	_dlg_card.name = "DialogueParchmentCard"
	_dlg_card.clip_contents = true
	_dlg_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_dlg_card.add_theme_stylebox_override("panel", _sb_dlg_card)
	_dlg_card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			dialogue_advance_requested.emit()
	)
	_dlg_wrap.add_child(_dlg_card)

	_dlg_body_vbox = VBoxContainer.new()
	_dlg_body_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_card.add_child(_dlg_body_vbox)

	_dlg_body_lbl = Label.new()
	_dlg_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dlg_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlg_body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_body_vbox.add_child(_dlg_body_lbl)

	_dlg_hint_lbl = Label.new()
	_dlg_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dlg_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_hint_lbl.visible = false
	_dlg_body_vbox.add_child(_dlg_hint_lbl)

	# Portrait frame on the left
	_dlg_portrait_frame = PanelContainer.new()
	_dlg_portrait_frame.name = "DialoguePortraitFrame"
	_dlg_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_portrait_frame.add_theme_stylebox_override("panel", _sb_portrait)
	_dlg_wrap.add_child(_dlg_portrait_frame)

	_dlg_portrait_clip = Control.new()
	_dlg_portrait_clip.clip_contents = true
	_dlg_portrait_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_portrait_frame.add_child(_dlg_portrait_clip)

	_dlg_portrait_rect = TextureRect.new()
	_dlg_portrait_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dlg_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_dlg_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_portrait_clip.add_child(_dlg_portrait_rect)

	_dlg_emblem_wrap = CenterContainer.new()
	_dlg_emblem_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg_emblem_wrap.visible = false
	_dlg_emblem_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_portrait_clip.add_child(_dlg_emblem_wrap)

	_dlg_emblem_vbox = VBoxContainer.new()
	_dlg_emblem_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_dlg_emblem_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_emblem_wrap.add_child(_dlg_emblem_vbox)

	_dlg_emblem_icon = TextureRect.new()
	_dlg_emblem_icon.texture = _load_ui_texture("icon_windbell.png")
	_dlg_emblem_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dlg_emblem_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_dlg_emblem_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dlg_emblem_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_emblem_vbox.add_child(_dlg_emblem_icon)

	_dlg_emblem_lbl = Label.new()
	_dlg_emblem_lbl.text = "居民"
	_dlg_emblem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dlg_emblem_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_emblem_vbox.add_child(_dlg_emblem_lbl)

	# Straddling dark-walnut speaker nameplate
	_dlg_nameplate = PanelContainer.new()
	_dlg_nameplate.name = "DialogueNameplate"
	_dlg_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_nameplate.add_theme_stylebox_override("panel", _sb_walnut_ears)
	_dlg_wrap.add_child(_dlg_nameplate)

	_dlg_name_lbl = Label.new()
	_dlg_name_lbl.text = "镇长 莫里斯"
	_dlg_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dlg_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dlg_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_nameplate.add_child(_dlg_name_lbl)


func _build_controls_help() -> void:
	_help_collapsed_btn = Button.new()
	_help_collapsed_btn.name = "ControlsHelpCollapsedTab"
	_help_collapsed_btn.text = "[H] 按键帮助 ▶"
	_help_collapsed_btn.focus_mode = Control.FOCUS_NONE
	_help_collapsed_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_help_collapsed_btn.add_theme_stylebox_override("normal", _sb_walnut_tab)
	_help_collapsed_btn.add_theme_stylebox_override("hover", _sb_walnut_tab_hover)
	_help_collapsed_btn.add_theme_stylebox_override("pressed", _sb_walnut_tab_pressed)
	_help_collapsed_btn.pressed.connect(func(): toggle_controls_help())
	_root.add_child(_help_collapsed_btn)

	_help_expanded_panel = PanelContainer.new()
	_help_expanded_panel.name = "ControlsHelpExpandedCard"
	_help_expanded_panel.visible = false
	_help_expanded_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_help_expanded_panel.add_theme_stylebox_override("panel", _sb_help_card)
	_root.add_child(_help_expanded_panel)

	var outer_vb := VBoxContainer.new()
	_help_expanded_panel.add_child(outer_vb)

	_help_header_btn = Button.new()
	_help_header_btn.text = "[H] 收起帮助 ▼"
	_help_header_btn.focus_mode = Control.FOCUS_NONE
	_help_header_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_help_header_btn.add_theme_stylebox_override("normal", _sb_walnut_tab)
	_help_header_btn.add_theme_stylebox_override("hover", _sb_walnut_tab_hover)
	_help_header_btn.add_theme_stylebox_override("pressed", _sb_walnut_tab_pressed)
	_help_header_btn.pressed.connect(func(): set_controls_help_expanded(false))
	outer_vb.add_child(_help_header_btn)

	_help_rows_margin = MarginContainer.new()
	_help_rows_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_vb.add_child(_help_rows_margin)

	_help_rows_vbox = VBoxContainer.new()
	_help_rows_margin.add_child(_help_rows_vbox)

	_help_row_pairs.clear()
	for pair in HELP_ROWS:
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_help_rows_vbox.add_child(hb)

		var k_lbl := Label.new()
		k_lbl.text = str(pair[0])
		k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(k_lbl)

		var d_lbl := Label.new()
		d_lbl.text = str(pair[1])
		d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(d_lbl)

		_help_row_pairs.append({"hbox": hb, "key_lbl": k_lbl, "desc_lbl": d_lbl})


func _build_status_panel() -> void:
	_status_panel = PanelContainer.new()
	_status_panel.name = "BottomLeftStatusCard"
	_status_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_status_panel.add_theme_stylebox_override("panel", _sb_oak_panel)
	_root.add_child(_status_panel)

	_status_vbox = VBoxContainer.new()
	_status_panel.add_child(_status_vbox)

	# Top row: gold coin + gold amount + hero name
	var top_hb := HBoxContainer.new()
	_status_vbox.add_child(top_hb)

	_gold_icon = TextureRect.new()
	_gold_icon.texture = _load_ui_texture("icon_gold_coin.png")
	_gold_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gold_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_gold_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_hb.add_child(_gold_icon)

	_gold_lbl = Label.new()
	_gold_lbl.text = "320G"
	_gold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_hb.add_child(_gold_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(spacer)

	_hero_lbl = Label.new()
	_hero_lbl.text = "艾伦"
	_hero_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hero_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_hb.add_child(_hero_lbl)

	# HP row
	_hp_row_margin = MarginContainer.new()
	_hp_row_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_vbox.add_child(_hp_row_margin)

	var hp_hb := HBoxContainer.new()
	_hp_row_margin.add_child(hp_hb)

	_hp_tag_lbl = Label.new()
	_hp_tag_lbl.text = "HP"
	_hp_tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_hb.add_child(_hp_tag_lbl)

	_hp_bar = ProgressBar.new()
	_hp_bar.show_percentage = false
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_bar.add_theme_stylebox_override("background", _sb_bar_track)
	_hp_bar.add_theme_stylebox_override("fill", _sb_bar_hp)
	_hp_bar.max_value = 180.0
	_hp_bar.value = 180.0
	hp_hb.add_child(_hp_bar)

	_hp_val_lbl = Label.new()
	_hp_val_lbl.text = "180/180"
	_hp_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_hb.add_child(_hp_val_lbl)

	# MP row
	_mp_row_margin = MarginContainer.new()
	_mp_row_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_vbox.add_child(_mp_row_margin)

	var mp_hb := HBoxContainer.new()
	_mp_row_margin.add_child(mp_hb)

	_mp_tag_lbl = Label.new()
	_mp_tag_lbl.text = "MP"
	_mp_tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mp_hb.add_child(_mp_tag_lbl)

	_mp_bar = ProgressBar.new()
	_mp_bar.show_percentage = false
	_mp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mp_bar.add_theme_stylebox_override("background", _sb_bar_track)
	_mp_bar.add_theme_stylebox_override("fill", _sb_bar_mp)
	_mp_bar.max_value = 45.0
	_mp_bar.value = 45.0
	mp_hb.add_child(_mp_bar)

	_mp_val_lbl = Label.new()
	_mp_val_lbl.text = "45/45"
	_mp_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mp_val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mp_hb.add_child(_mp_val_lbl)

	# Bag / Equip walnut button
	_bag_btn = Button.new()
	_bag_btn.text = "[B] 行囊 / 装备"
	_bag_btn.focus_mode = Control.FOCUS_NONE
	_bag_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bag_btn.add_theme_stylebox_override("normal", _sb_walnut_tab)
	_bag_btn.add_theme_stylebox_override("hover", _sb_walnut_tab_hover)
	_bag_btn.add_theme_stylebox_override("pressed", _sb_walnut_tab_pressed)
	_bag_btn.pressed.connect(_trigger_bag_request)
	_status_vbox.add_child(_bag_btn)


# ---------------------------------------------------------------------------
# Responsive Layout (1080p / 1440p)
# ---------------------------------------------------------------------------
func _get_viewport_size_safe() -> Vector2:
	var vp := get_viewport()
	if vp != null:
		var sz := vp.get_visible_rect().size
		if sz.x > 100.0 and sz.y > 100.0:
			return sz
	return Vector2(1920.0, 1080.0)


func _scale_factor(vp: Vector2) -> float:
	return clampf(minf(vp.y / 1080.0, vp.x / 1920.0), 0.68, 1.85)


func _apply_layout() -> void:
	if _root == null:
		return
	var vp := _get_viewport_size_safe()
	var s := _scale_factor(vp)
	var margin := roundf(24.0 * s)

	# Update scaled 9-slice content margins for crisp proportions across 1080p/1440p
	_sb_banner.content_margin_left = 74.0 * s
	_sb_banner.content_margin_right = 74.0 * s
	_sb_banner.content_margin_top = 10.0 * s
	_sb_banner.content_margin_bottom = 24.0 * s

	_sb_oak_panel.content_margin_left = 34.0 * s
	_sb_oak_panel.content_margin_top = 30.0 * s
	_sb_oak_panel.content_margin_right = 34.0 * s
	_sb_oak_panel.content_margin_bottom = 30.0 * s

	_sb_help_card.content_margin_left = 38.0 * s
	_sb_help_card.content_margin_top = 30.0 * s
	_sb_help_card.content_margin_right = 38.0 * s
	_sb_help_card.content_margin_bottom = 36.0 * s

	_sb_portrait.content_margin_left = 20.0 * s
	_sb_portrait.content_margin_top = 20.0 * s
	_sb_portrait.content_margin_right = 20.0 * s
	_sb_portrait.content_margin_bottom = 20.0 * s

	# 1. Top-left Area Banner
	_banner_target_pos = Vector2(margin, margin)
	if _banner_bell != null:
		_banner_bell.custom_minimum_size = Vector2(36.0 * s, 36.0 * s)
	if _banner_hbox != null:
		_banner_hbox.add_theme_constant_override("separation", roundi(12.0 * s))
	if _banner_lbl != null:
		_style_label(_banner_lbl, _font_ui, roundi(25.0 * s), COL_INK_DARK)
	if _banner_panel != null:
		_banner_panel.custom_minimum_size = Vector2(460.0 * s, 84.0 * s)
		_banner_panel.reset_size()
		_banner_panel.size = Vector2(maxf(460.0 * s, _banner_panel.get_combined_minimum_size().x), maxf(84.0 * s, _banner_panel.get_combined_minimum_size().y))
		_banner_panel.position = _banner_target_pos

	# 2. Top-right Circular Oak Minimap & Compass (~23% screen height)
	var map_d := roundf(vp.y * 0.232)
	if _minimap_wrap != null:
		_minimap_wrap.size = Vector2(map_d, map_d)
		_minimap_wrap.position = Vector2(vp.x - map_d - margin, margin * 0.85)
		if _minimap_canvas != null:
			_minimap_canvas.queue_redraw()

	# 5. Middle-left Elevator Floor Menu (below area banner, well above bottom-left status card)
	if _elev_panel != null:
		var elev_w := roundf(344.0 * s)
		if _elev_vbox != null:
			_elev_vbox.add_theme_constant_override("separation", roundi(10.0 * s))
		if _elev_title_lbl != null:
			_style_label(_elev_title_lbl, _font_ui, roundi(22.0 * s), COL_INK_DARK)
		if _elev_sep != null:
			_elev_sep.custom_minimum_size = Vector2(0.0, maxf(1.5, 2.0 * s))
		for row in _elev_rows:
			var rbtn := row["btn"] as Button
			var rhb := row["hbox"] as HBoxContainer
			var rbell := row["bell"] as TextureRect
			var rlbl := row["lbl"] as Label
			rbtn.custom_minimum_size = Vector2(elev_w - 56.0 * s, roundf(46.0 * s))
			rhb.add_theme_constant_override("separation", roundi(8.0 * s))
			rhb.offset_left = 10.0 * s
			rhb.offset_right = -10.0 * s
			rhb.offset_top = 0.0
			rhb.offset_bottom = 0.0
			rbell.custom_minimum_size = Vector2(24.0 * s, 24.0 * s)
			_style_label(rlbl, _font_ui, roundi(19.0 * s), COL_INK_DARK)
		_elev_panel.custom_minimum_size = Vector2(elev_w, 0.0)
		_elev_panel.reset_size()
		var elev_min := _elev_panel.get_combined_minimum_size()
		_elev_panel.size = Vector2(maxf(elev_w, elev_min.x), elev_min.y)
		var banner_bot := _banner_target_pos.y + 84.0 * s
		var elev_y := maxf(banner_bot + 28.0 * s, roundf(vp.y * 0.24))
		_elev_panel.position = Vector2(margin, elev_y)

	# 7. Bottom-left Gold & HP/MP + [B] Bag card
	var status_w := roundf(348.0 * s)
	if _status_panel != null:
		if _status_vbox != null:
			_status_vbox.add_theme_constant_override("separation", roundi(8.0 * s))
		if _hp_row_margin != null:
			_hp_row_margin.add_theme_constant_override("margin_left", roundi(6.0 * s))
		if _mp_row_margin != null:
			_mp_row_margin.add_theme_constant_override("margin_left", roundi(6.0 * s))
		if _gold_icon != null:
			_gold_icon.custom_minimum_size = Vector2(28.0 * s, 28.0 * s)
		if _gold_lbl != null:
			_style_label(_gold_lbl, _font_num, roundi(22.0 * s), COL_INK_DARK)
		if _hero_lbl != null:
			_style_label(_hero_lbl, _font_ui, roundi(19.0 * s), COL_INK_DARK)
		if _hp_tag_lbl != null:
			_style_label(_hp_tag_lbl, _font_num, roundi(15.0 * s), Color("#8F2918"))
			_hp_tag_lbl.custom_minimum_size = Vector2(30.0 * s, 0.0)
		if _mp_tag_lbl != null:
			_style_label(_mp_tag_lbl, _font_num, roundi(15.0 * s), Color("#1F5A70"))
			_mp_tag_lbl.custom_minimum_size = Vector2(30.0 * s, 0.0)
		if _hp_bar != null:
			_hp_bar.custom_minimum_size = Vector2(128.0 * s, 20.0 * s)
		if _mp_bar != null:
			_mp_bar.custom_minimum_size = Vector2(128.0 * s, 20.0 * s)
		if _hp_val_lbl != null:
			_style_label(_hp_val_lbl, _font_num, roundi(15.0 * s), COL_INK_DARK)
			_hp_val_lbl.custom_minimum_size = Vector2(72.0 * s, 0.0)
		if _mp_val_lbl != null:
			_style_label(_mp_val_lbl, _font_num, roundi(15.0 * s), COL_INK_DARK)
			_mp_val_lbl.custom_minimum_size = Vector2(72.0 * s, 0.0)
		if _bag_btn != null:
			_bag_btn.add_theme_font_override("font", _font_ui)
			_bag_btn.add_theme_font_size_override("font_size", roundi(17.0 * s))
			_bag_btn.add_theme_color_override("font_color", COL_CREAM_TEXT)
			_bag_btn.add_theme_color_override("font_hover_color", Color("#FFF0B8"))
			_bag_btn.add_theme_color_override("font_outline_color", COL_CREAM_OUTLINE)
			_bag_btn.add_theme_constant_override("outline_size", 3)
			_bag_btn.custom_minimum_size = Vector2(0.0, roundf(40.0 * s))
		_status_panel.custom_minimum_size = Vector2(status_w, 0.0)
		_status_panel.reset_size()
		var st_min := _status_panel.get_combined_minimum_size()
		_status_panel.size = Vector2(maxf(status_w, st_min.x), st_min.y)
		_status_panel.position = Vector2(margin, vp.y - _status_panel.size.y - margin)

	# 6. Bottom-right Controls Help (Collapsed tab + Expanded card)
	if _help_collapsed_btn != null:
		_help_collapsed_btn.add_theme_font_override("font", _font_ui)
		_help_collapsed_btn.add_theme_font_size_override("font_size", roundi(19.0 * s))
		_help_collapsed_btn.add_theme_color_override("font_color", COL_CREAM_TEXT)
		_help_collapsed_btn.add_theme_color_override("font_hover_color", Color("#FFF0B8"))
		_help_collapsed_btn.add_theme_color_override("font_outline_color", COL_CREAM_OUTLINE)
		_help_collapsed_btn.add_theme_constant_override("outline_size", 3)
		_help_collapsed_btn.custom_minimum_size = Vector2(roundf(212.0 * s), roundf(50.0 * s))
		_help_collapsed_btn.reset_size()
		var hc_min := _help_collapsed_btn.get_combined_minimum_size()
		_help_collapsed_btn.size = Vector2(maxf(roundf(212.0 * s), hc_min.x), maxf(roundf(50.0 * s), hc_min.y))
		_help_collapsed_btn.position = Vector2(
			vp.x - _help_collapsed_btn.size.x - margin,
			vp.y - _help_collapsed_btn.size.y - margin
		)

	if _help_expanded_panel != null:
		var help_w := roundf(372.0 * s)
		if _help_header_btn != null:
			_help_header_btn.add_theme_font_override("font", _font_ui)
			_help_header_btn.add_theme_font_size_override("font_size", roundi(18.0 * s))
			_help_header_btn.add_theme_color_override("font_color", COL_CREAM_TEXT)
			_help_header_btn.add_theme_color_override("font_hover_color", Color("#FFF0B8"))
			_help_header_btn.add_theme_color_override("font_outline_color", COL_CREAM_OUTLINE)
			_help_header_btn.add_theme_constant_override("outline_size", 3)
			_help_header_btn.custom_minimum_size = Vector2(0.0, roundf(42.0 * s))
		if _help_rows_margin != null:
			_help_rows_margin.add_theme_constant_override("margin_left", roundi(8.0 * s))
			_help_rows_margin.add_theme_constant_override("margin_right", roundi(8.0 * s))
			_help_rows_margin.add_theme_constant_override("margin_top", roundi(4.0 * s))
			_help_rows_margin.add_theme_constant_override("margin_bottom", roundi(8.0 * s))
		if _help_rows_vbox != null:
			_help_rows_vbox.add_theme_constant_override("separation", roundi(7.0 * s))
		for pair in _help_row_pairs:
			var kl := pair["key_lbl"] as Label
			var dl := pair["desc_lbl"] as Label
			_style_label(kl, _font_num, roundi(16.0 * s), Color("#754418"))
			_style_label(dl, _font_ui, roundi(16.0 * s), COL_INK_DARK)
		_help_expanded_panel.custom_minimum_size = Vector2(help_w, 0.0)
		_help_expanded_panel.reset_size()
		var he_min := _help_expanded_panel.get_combined_minimum_size()
		_help_expanded_panel.size = Vector2(maxf(help_w, he_min.x), he_min.y)
		_help_expanded_panel.position = Vector2(
			vp.x - _help_expanded_panel.size.x - margin,
			vp.y - _help_expanded_panel.size.y - margin
		)

	# 4 & 3. Bottom-center Dialogue Box + Lower-center [E] Prompt
	_layout_dialogue_and_prompt()


func _layout_dialogue_and_prompt() -> void:
	if _dlg_wrap == null:
		return
	var vp := _get_viewport_size_safe()
	var s := _scale_factor(vp)
	var margin := roundf(24.0 * s)

	# Dialogue width ~52% of screen width, safely clamped between side panels
	var max_side_clear_w := vp.x - (roundf(348.0 * s) + margin + 28.0 * s) * 2.0
	var dlg_w := clampf(vp.x * 0.52, minf(760.0 * s, max_side_clear_w), max_side_clear_w)
	var port_sz := roundf(188.0 * s)
	var card_h := roundf(188.0 * s)
	var nameplate_h := roundf(46.0 * s)
	var nameplate_rise := roundf(22.0 * s)
	var wrap_h := maxf(port_sz, card_h + nameplate_rise)

	var card_x := port_sz - 14.0 * s
	var card_w := dlg_w - card_x
	var pad_l := 40.0 * s
	var pad_r := 44.0 * s
	var pad_t := 40.0 * s
	var pad_b := 34.0 * s
	var text_w := maxf(240.0, card_w - pad_l - pad_r)

	if _dlg_body_lbl != null:
		_style_label(_dlg_body_lbl, _font_body, roundi(22.0 * s), COL_INK_DARK)
		_dlg_body_lbl.add_theme_constant_override("line_spacing", roundi(10.0 * s)) # ~1.45x line height
		_dlg_body_lbl.custom_minimum_size = Vector2(text_w, 0.0)
	if _dlg_hint_lbl != null:
		_style_label(_dlg_hint_lbl, _font_ui, roundi(15.0 * s), Color("#4A301A"))

	if _dlg_card != null:
		# Generous bottom/right padding keeps "按 [E / 空格] 继续" strictly inside inner parchment hairline
		_sb_dlg_card.content_margin_left = pad_l
		_sb_dlg_card.content_margin_right = pad_r
		_sb_dlg_card.content_margin_top = pad_t
		_sb_dlg_card.content_margin_bottom = pad_b
		_dlg_card.custom_minimum_size = Vector2(card_w, card_h)
		_dlg_card.reset_size()
		var card_min := _dlg_card.get_combined_minimum_size()
		var actual_card_h := maxf(card_h, card_min.y)
		wrap_h = maxf(port_sz, actual_card_h + nameplate_rise)
		_dlg_card.size = Vector2(card_w, actual_card_h)
		_dlg_card.position = Vector2(card_x, wrap_h - actual_card_h)

	_dlg_wrap.size = Vector2(dlg_w, wrap_h)
	_dlg_wrap.position = Vector2((vp.x - dlg_w) * 0.5, vp.y - wrap_h - margin)

	if _dlg_portrait_frame != null:
		_dlg_portrait_frame.size = Vector2(port_sz, port_sz)
		_dlg_portrait_frame.position = Vector2(0.0, wrap_h - port_sz)
		if _dlg_portrait_clip != null:
			_dlg_portrait_clip.custom_minimum_size = Vector2(port_sz - 40.0 * s, port_sz - 40.0 * s)
		if _dlg_emblem_icon != null:
			_dlg_emblem_icon.custom_minimum_size = Vector2(54.0 * s, 54.0 * s)
		if _dlg_emblem_lbl != null:
			_style_label(_dlg_emblem_lbl, _font_ui, roundi(19.0 * s), COL_INK_DARK)

	if _dlg_nameplate != null and _dlg_name_lbl != null:
		_style_label(_dlg_name_lbl, _font_ui, roundi(21.0 * s), COL_CREAM_TEXT, true)
		_dlg_nameplate.custom_minimum_size = Vector2(roundf(268.0 * s), nameplate_h)
		_dlg_nameplate.reset_size()
		var np_min := _dlg_nameplate.get_combined_minimum_size()
		_dlg_nameplate.size = Vector2(maxf(roundf(268.0 * s), np_min.x), maxf(nameplate_h, np_min.y))
		var np_x := port_sz + 18.0 * s
		var card_top := _dlg_card.position.y if _dlg_card != null else (wrap_h - card_h)
		var np_y := card_top - _dlg_nameplate.size.y * 0.46
		_dlg_nameplate.position = Vector2(np_x, np_y)

	_layout_prompt_position()


func _layout_prompt_position() -> void:
	if _prompt_panel == null or _prompt_lbl == null:
		return
	var vp := _get_viewport_size_safe()
	var s := _scale_factor(vp)
	_style_label(_prompt_lbl, _font_ui, roundi(20.0 * s), COL_CREAM_TEXT, true)
	_prompt_panel.custom_minimum_size = Vector2(roundf(256.0 * s), roundf(50.0 * s))
	_prompt_panel.reset_size()
	var pr_min := _prompt_panel.get_combined_minimum_size()
	_prompt_panel.size = Vector2(maxf(roundf(256.0 * s), pr_min.x), maxf(roundf(50.0 * s), pr_min.y))

	var bottom_y := vp.y - roundf(118.0 * s)
	if (_dlg_open or _showcase_preview) and _dlg_wrap != null:
		bottom_y = _dlg_wrap.position.y - _prompt_panel.size.y - roundf(36.0 * s)
	_prompt_panel.position = Vector2((vp.x - _prompt_panel.size.x) * 0.5, bottom_y)


# ---------------------------------------------------------------------------
# Live Minimap Drawing (from layout_spec_r21.json + live player/NPCs)
# ---------------------------------------------------------------------------
func _draw_minimap_contents(canvas: Control) -> void:
	var sz := canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var center := sz * 0.5
	# Inner clear aperture of minimap_oak_bezel.png is r = 184/256 = 0.359 of full size
	var r_inner := sz.x * 0.362
	var view_radius_m := 34.0
	var px_per_m := r_inner / view_radius_m

	var map_world_center := Vector2(_player_pos.x, _player_pos.z)
	if _showcase_preview:
		map_world_center = _fountain_xz + Vector2(-0.8, 1.8)

	# 1. Base parchment circle so edges outside plaza disc stay warm parchment
	canvas.draw_circle(center, r_inner, Color("#EFE1C2"))

	# 2. Plaza hand-drawn cobblestone parchment disc mapped to world (0, -4)
	var plaza_tex := _load_ui_texture("minimap_plaza_parchment.png")
	if plaza_tex != null:
		const N_SEG := 48
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		for i in range(N_SEG):
			var ang := (float(i) / float(N_SEG)) * TAU
			var dir := Vector2(cos(ang), sin(ang))
			var pt := center + dir * r_inner
			var world_xz := map_world_center + dir * view_radius_m
			var rel_plaza := world_xz - _fountain_xz
			# In minimap_plaza_parchment.png, fountain is at (0.5, 0.5) and cobble disc radius 0.375 = 30m
			var uv := (Vector2(0.5, 0.5) + rel_plaza * (0.375 / 30.0)).clamp(Vector2(0.005, 0.005), Vector2(0.995, 0.995))
			pts.append(pt)
			cols.append(Color.WHITE)
			uvs.append(uv)
		canvas.draw_polygon(pts, cols, uvs, plaza_tex)

	# Helper closure-like inline world->screen mapper
	var cur_tier := _tier_key_for_y(_player_pos.y)

	# 3. Walkable decks & bridges (tinted gently so active tier pops cleanly)
	for dk in _map_decks:
		var tkey := str(dk.get("tier", "+24m"))
		var is_active_tier := (tkey == cur_tier)
		var fill_c := Color(0.87, 0.77, 0.60, 0.52 if is_active_tier else 0.24)
		var edge_c := Color(0.45, 0.31, 0.19, 0.55 if is_active_tier else 0.22)
		var poly := _deck_to_screen_poly(dk, map_world_center, center, px_per_m)
		if poly.size() >= 3 and _poly_touches_circle(poly, center, r_inner):
			var clipped := _clip_poly_to_circle(poly, center, r_inner - 1.5)
			if clipped.size() >= 3:
				canvas.draw_colored_polygon(clipped, fill_c)
				_draw_poly_outline(canvas, clipped, edge_c, 1.0)

	# 4. Bridges & stairs
	for br in _map_bridges:
		var p0a := br.get("p0", [0, 0, 0]) as Array
		var p1a := br.get("p1", [0, 0, 0]) as Array
		var w0 := Vector2(float(p0a[0]), float(p0a[2]))
		var w1 := Vector2(float(p1a[0]), float(p1a[2]))
		var bw := float(br.get("width_m", 4.5))
		var bpoly := _segment_box_to_screen_poly(w0, w1, bw, map_world_center, center, px_per_m)
		if _poly_touches_circle(bpoly, center, r_inner):
			var bc := _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
			if bc.size() >= 3:
				canvas.draw_colored_polygon(bc, Color(0.84, 0.73, 0.55, 0.72))
				_draw_poly_outline(canvas, bc, Color("#5A3B22"), 1.2)

	for st in _map_stairs:
		var p0a := st.get("p0", [0, 0, 0]) as Array
		var p1a := st.get("p1", [0, 0, 0]) as Array
		var w0 := Vector2(float(p0a[0]), float(p0a[2]))
		var w1 := Vector2(float(p1a[0]), float(p1a[2]))
		var sw := float(st.get("width_m", 3.0))
		var spoly := _segment_box_to_screen_poly(w0, w1, sw, map_world_center, center, px_per_m)
		if _poly_touches_circle(spoly, center, r_inner):
			var sc_poly := _clip_poly_to_circle(spoly, center, r_inner - 1.5)
			if sc_poly.size() >= 3:
				canvas.draw_colored_polygon(sc_poly, Color("#E9D7B6"))
				_draw_poly_outline(canvas, sc_poly, Color("#6C4B2F"), 1.1)
			# Step rungs
			for k in range(1, 5):
				var t := float(k) / 5.0
				var mid := w0.lerp(w1, t)
				var dir := (w1 - w0).normalized()
				var perp := Vector2(-dir.y, dir.x) * (sw * 0.42)
				var a := center + (mid - perp - map_world_center) * px_per_m
				var b := center + (mid + perp - map_world_center) * px_per_m
				if a.distance_to(center) < r_inner - 2.0 and b.distance_to(center) < r_inner - 2.0:
					canvas.draw_line(a, b, Color(0.42, 0.28, 0.16, 0.75), 1.0, true)

	# 5. Live Fountain marker & Giant Windmill marker
	var f_pt := center + (_fountain_xz - map_world_center) * px_per_m
	if f_pt.distance_to(center) < r_inner - 4.0:
		var fr := clampf(2.4 * px_per_m, 4.5, 10.0)
		canvas.draw_circle(f_pt, fr + 1.5, Color("#4B321F"))
		canvas.draw_circle(f_pt, fr, Color("#3DBCC6"))
		canvas.draw_circle(f_pt, fr * 0.42, Color("#DDFBFB"))

	var wm_pt := center + (_windmill_xz - map_world_center) * px_per_m
	if wm_pt.distance_to(center) < r_inner - 4.0:
		var wr := clampf(3.8 * px_per_m, 6.0, 12.0)
		canvas.draw_circle(wm_pt, wr, Color("#E7D6B6"))
		canvas.draw_arc(wm_pt, wr, 0.0, TAU, 24, Color("#4B321F"), 1.6, true)
		canvas.draw_circle(wm_pt, wr * 0.45, Color("#B85534"))

	# Elevator shaft gold square
	var el_pt := center + (_elevator_xz - map_world_center) * px_per_m
	if el_pt.distance_to(center) < r_inner - 4.0:
		var es := clampf(2.0 * px_per_m, 4.5, 8.5)
		var er := Rect2(el_pt - Vector2(es, es), Vector2(es * 2.0, es * 2.0))
		canvas.draw_rect(er, Color("#E5B852"), true)
		canvas.draw_rect(er, Color("#3B2212"), false, 1.5)

	# 6. Buildings (terracotta red roof blocks, matching ui_style_A.png)
	for b in _map_buildings:
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var bw := float(b.get("w", 6.0))
		var bd := float(b.get("d", 5.0))
		var byaw := float(b.get("yaw_deg", 0.0))
		var btier := str(b.get("tier", "+24m"))
		var bpoly := _oriented_rect_to_screen_poly(Vector2(bx, bz), bw, bd, byaw, map_world_center, center, px_per_m)
		if not _poly_touches_circle(bpoly, center, r_inner):
			continue
		var clipped_b := _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
		if clipped_b.size() < 3:
			continue
		var alpha_b := 0.96 if btier == cur_tier else 0.58
		canvas.draw_colored_polygon(clipped_b, Color(0.73, 0.34, 0.21, alpha_b))
		_draw_poly_outline(canvas, clipped_b, Color(0.26, 0.14, 0.08, alpha_b), 1.4)
		# Roof ridge accent line along local X axis
		var rbasis := Basis(Vector3.UP, deg_to_rad(byaw))
		var p_l := rbasis * Vector3(-bw * 0.36, 0.0, 0.0)
		var p_r := rbasis * Vector3(bw * 0.36, 0.0, 0.0)
		var s_l := center + (Vector2(bx + p_l.x, bz + p_l.z) - map_world_center) * px_per_m
		var s_r := center + (Vector2(bx + p_r.x, bz + p_r.z) - map_world_center) * px_per_m
		if s_l.distance_to(center) < r_inner - 3.0 and s_r.distance_to(center) < r_inner - 3.0:
			canvas.draw_line(s_l, s_r, Color(0.92, 0.62, 0.42, alpha_b), 1.3, true)

	# 7. Entrances & Shops (golden dots)
	for dr in _map_doors:
		var parr := dr.get("pos", [0, 0, 0]) as Array
		var dp := center + (Vector2(float(parr[0]), float(parr[2])) - map_world_center) * px_per_m
		if dp.distance_to(center) <= r_inner - 4.0:
			canvas.draw_circle(dp, 3.6, Color("#3B2212"))
			canvas.draw_circle(dp, 2.5, Color("#F2C249"))
	for sh in _map_shops:
		var sp := center + (Vector2(float(sh.get("x", 0.0)), float(sh.get("z", 0.0))) - map_world_center) * px_per_m
		if sp.distance_to(center) <= r_inner - 4.0:
			canvas.draw_circle(sp, 3.2, Color("#3B2212"))
			canvas.draw_circle(sp, 2.2, Color("#E59A3C"))

	# 8. NPCs (emerald green dots)
	var npcs_src := _map_npcs_live if not _map_npcs_live.is_empty() else _map_npcs_static
	for np in npcs_src:
		var npt := center + (Vector2(float(np.get("x", 0.0)), float(np.get("z", 0.0))) - map_world_center) * px_per_m
		if npt.distance_to(center) <= r_inner - 4.0:
			canvas.draw_circle(npt, 3.4, Color("#FFF6E3"))
			canvas.draw_circle(npt, 2.4, Color("#3B9C57"))

	# 9. Player live position & facing arrow
	var p_screen := center + (Vector2(_player_pos.x, _player_pos.z) - map_world_center) * px_per_m
	if p_screen.distance_to(center) <= r_inner - 3.0:
		var yaw_r := deg_to_rad(_player_yaw_deg)
		var fwd := Vector2(sin(yaw_r), cos(yaw_r)).normalized()
		var right := Vector2(fwd.y, -fwd.x)
		var arrow_r := clampf(sz.x * 0.032, 6.0, 10.0)
		var tip := p_screen + fwd * arrow_r
		var left_w := p_screen - fwd * (arrow_r * 0.65) - right * (arrow_r * 0.62)
		var notch := p_screen - fwd * (arrow_r * 0.25)
		var right_w := p_screen - fwd * (arrow_r * 0.65) + right * (arrow_r * 0.62)
		var arrow_pts := PackedVector2Array([tip, left_w, notch, right_w])
		canvas.draw_colored_polygon(arrow_pts, Color("#D63C27"))
		_draw_poly_outline(canvas, arrow_pts, Color("#FFF6E3"), 1.6)


func _tier_key_for_y(y: float) -> String:
	if y < 6.0:
		return "0m"
	elif y < 18.0:
		return "+12m"
	elif y < 30.0:
		return "+24m"
	elif y < 41.0:
		return "+34m"
	return "+46m"


func _deck_to_screen_poly(dk: Dictionary, world_c: Vector2, screen_c: Vector2, ppm: float) -> PackedVector2Array:
	var kind := str(dk.get("kind", "rect"))
	if kind == "oriented_rect":
		return _oriented_rect_to_screen_poly(
			Vector2(float(dk.get("cx", 0.0)), float(dk.get("cz", 0.0))),
			float(dk.get("w", 4.0)),
			float(dk.get("d", 4.0)),
			float(dk.get("yaw_deg", 0.0)),
			world_c, screen_c, ppm
		)
	var x0 := float(dk.get("x0", 0.0))
	var x1 := float(dk.get("x1", 0.0))
	var z0 := float(dk.get("z0", 0.0))
	var z1 := float(dk.get("z1", 0.0))
	var pts := PackedVector2Array()
	var dk_pts: Array[Vector2] = [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	for v: Vector2 in dk_pts:
		pts.append(screen_c + (v - world_c) * ppm)
	return pts


func _oriented_rect_to_screen_poly(
	center_xz: Vector2,
	w: float,
	d: float,
	yaw_deg: float,
	world_c: Vector2,
	screen_c: Vector2,
	ppm: float
) -> PackedVector2Array:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var hw := w * 0.5
	var hd := d * 0.5
	var pts := PackedVector2Array()
	var locs: Array[Vector3] = [Vector3(-hw, 0.0, -hd), Vector3(hw, 0.0, -hd), Vector3(hw, 0.0, hd), Vector3(-hw, 0.0, hd)]
	for loc: Vector3 in locs:
		var r: Vector3 = b * loc
		var wp := Vector2(center_xz.x + r.x, center_xz.y + r.z)
		pts.append(screen_c + (wp - world_c) * ppm)
	return pts


func _segment_box_to_screen_poly(
	w0: Vector2,
	w1: Vector2,
	width_m: float,
	world_c: Vector2,
	screen_c: Vector2,
	ppm: float
) -> PackedVector2Array:
	var dir := w1 - w0
	if dir.length_squared() < 0.0001:
		return PackedVector2Array()
	dir = dir.normalized()
	var perp := Vector2(-dir.y, dir.x) * (width_m * 0.5)
	var pts := PackedVector2Array()
	var seg_pts: Array[Vector2] = [w0 - perp, w1 - perp, w1 + perp, w0 + perp]
	for v: Vector2 in seg_pts:
		pts.append(screen_c + (v - world_c) * ppm)
	return pts


func _poly_touches_circle(poly: PackedVector2Array, c: Vector2, r: float) -> bool:
	if poly.is_empty():
		return false
	var r2 := (r + 4.0) * (r + 4.0)
	for p in poly:
		if p.distance_squared_to(c) <= r2:
			return true
	var b := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		b = b.expand(p)
	var clamped := Vector2(clampf(c.x, b.position.x, b.end.x), clampf(c.y, b.position.y, b.end.y))
	return clamped.distance_squared_to(c) <= r2


func _clip_poly_to_circle(poly: PackedVector2Array, c: Vector2, r: float) -> PackedVector2Array:
	# Exact Sutherland-Hodgman clip against a 24-gon circle inside bezel
	const N_CLIP := 24
	var cur := poly
	for i in range(N_CLIP):
		if cur.size() < 3:
			return PackedVector2Array()
		var a0 := (float(i) / float(N_CLIP)) * TAU
		var a1 := (float(i + 1) / float(N_CLIP)) * TAU
		var p0 := c + Vector2(cos(a0), sin(a0)) * r
		var p1 := c + Vector2(cos(a1), sin(a1)) * r
		var edge := p1 - p0
		var next := PackedVector2Array()
		for j in range(cur.size()):
			var s_pt := cur[j]
			var e_pt := cur[(j + 1) % cur.size()]
			var s_in := edge.cross(s_pt - p0) >= 0.0
			var e_in := edge.cross(e_pt - p0) >= 0.0
			if e_in:
				if not s_in:
					next.append(_line_intersect(s_pt, e_pt, p0, p1))
				next.append(e_pt)
			elif s_in:
				next.append(_line_intersect(s_pt, e_pt, p0, p1))
		cur = next

	if cur.size() < 3:
		return PackedVector2Array()

	# Deduplicate consecutive vertices < 0.35 px apart (including last-to-first wrap)
	const MIN_VERT_DIST_SQ := 0.35 * 0.35
	var dedup := PackedVector2Array()
	for pt in cur:
		if dedup.is_empty() or dedup[dedup.size() - 1].distance_squared_to(pt) >= MIN_VERT_DIST_SQ:
			dedup.append(pt)
	while dedup.size() >= 2 and dedup[dedup.size() - 1].distance_squared_to(dedup[0]) < MIN_VERT_DIST_SQ:
		dedup.remove_at(dedup.size() - 1)
	if dedup.size() < 3:
		return PackedVector2Array()

	# Remove collinear / spike vertices so Ear-Clipping triangulation never sees zero-height wedges
	var clean := PackedVector2Array()
	var dn := dedup.size()
	for k in range(dn):
		var prev_pt := dedup[(k - 1 + dn) % dn]
		var cur_pt := dedup[k]
		var next_pt := dedup[(k + 1) % dn]
		var e1 := cur_pt - prev_pt
		var e2 := next_pt - cur_pt
		if e1.length_squared() < MIN_VERT_DIST_SQ or e2.length_squared() < MIN_VERT_DIST_SQ:
			continue
		if absf(e1.normalized().cross(e2.normalized())) < 0.015:
			continue
		clean.append(cur_pt)

	if clean.size() < 3:
		return PackedVector2Array()

	# Require non-degenerate polygon area >= 1.5 px^2
	var area2 := 0.0
	var cn := clean.size()
	for k in range(cn):
		var a := clean[k]
		var b := clean[(k + 1) % cn]
		area2 += a.x * b.y - b.x * a.y
	if absf(area2) * 0.5 < 1.5:
		return PackedVector2Array()
	return clean


func _line_intersect(p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2) -> Vector2:
	var d1 := p2 - p1
	var d2 := p4 - p3
	var denom := d1.cross(d2)
	if absf(denom) < 1e-6:
		return p2
	var t := (p3 - p1).cross(d2) / denom
	return p1 + d1 * t


func _draw_poly_outline(canvas: Control, poly: PackedVector2Array, col: Color, width: float) -> void:
	if poly.size() < 2:
		return
	var closed := PackedVector2Array(poly)
	closed.append(poly[0])
	canvas.draw_polyline(closed, col, width, true)


# ---------------------------------------------------------------------------
# Internal State Helpers & Town Polling
# ---------------------------------------------------------------------------
func _sync_component_visibility() -> void:
	if _banner_panel != null:
		_banner_panel.visible = _hud_visible
	if _minimap_wrap != null:
		_minimap_wrap.visible = _hud_visible
	if _status_panel != null:
		_status_panel.visible = _hud_visible
	if _elev_panel != null:
		_elev_panel.visible = _hud_visible and (_elev_open or _showcase_preview)
	if _dlg_wrap != null:
		_dlg_wrap.visible = _hud_visible and (_dlg_open or _showcase_preview)
	if _prompt_panel != null:
		_prompt_panel.visible = _hud_visible and (_prompt_open or _showcase_preview)
	if _help_collapsed_btn != null:
		_help_collapsed_btn.visible = _hud_visible and (not _controls_expanded or _showcase_preview)
	if _help_expanded_panel != null:
		_help_expanded_panel.visible = _hud_visible and _controls_expanded and (not _showcase_preview)


func _play_banner_slide_tween() -> void:
	if _banner_panel == null:
		return
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_panel.position = _banner_target_pos + Vector2(-28.0, 0.0)
	_banner_panel.modulate.a = 0.15
	_banner_tween = create_tween().set_parallel(true)
	_banner_tween.tween_property(_banner_panel, "position:x", _banner_target_pos.x, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(_banner_panel, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _row_index_for_stop(stop_idx: int) -> int:
	for i in range(ELEV_FLOORS.size()):
		if int(ELEV_FLOORS[i]["stop_idx"]) == stop_idx:
			return i
	return 0


func _move_elevator_focus(delta_row: int) -> void:
	_elev_focus_row = clampi(_elev_focus_row + delta_row, 0, ELEV_FLOORS.size() - 1)
	_refresh_elevator_rows()


func _confirm_elevator_stop(stop_idx: int) -> void:
	close_elevator_menu()
	if elevator_floor_selected.get_connections().is_empty():
		if _links_builder_ref != null and _links_builder_ref.has_method("move_to_stop"):
			_links_builder_ref.call("move_to_stop", stop_idx)
	elevator_floor_selected.emit(stop_idx)


func _refresh_elevator_rows() -> void:
	for i in range(_elev_rows.size()):
		var row := _elev_rows[i]
		var rbtn := row["btn"] as Button
		var rbell := row["bell"] as TextureRect
		var rlbl := row["lbl"] as Label
		var stop_idx := int(row["stop_idx"])
		var base_txt := str(row["base_label"])
		var is_cur := (stop_idx == _elev_current_stop)
		var is_sel := (i == _elev_focus_row)

		rlbl.text = ("%s（当前）" % base_txt) if is_cur else base_txt
		rbell.modulate.a = 1.0 if is_sel else 0.0
		rbtn.add_theme_stylebox_override("normal", _sb_elev_active if is_sel else _sb_elev_idle)
		rlbl.add_theme_color_override("font_color", COL_INK_DARK if is_sel else Color("#4C321F"))


func _trigger_bag_request() -> void:
	bag_requested.emit()
	if _shop_ui_ref != null and is_instance_valid(_shop_ui_ref):
		var is_open := _shop_ui_ref.has_method("is_menu_open") and bool(_shop_ui_ref.call("is_menu_open"))
		if is_open:
			if str(_shop_ui_ref.get("_active_service")) == "bag_equip" and _shop_ui_ref.has_method("close_menu"):
				_shop_ui_ref.call("close_menu")
		elif _shop_ui_ref.has_method("open_service"):
			if _shop_ui_ref is CanvasLayer:
				(_shop_ui_ref as CanvasLayer).visible = true
			_shop_ui_ref.call("open_service", "bag_equip")


func _on_runner_node_displayed(_scene_id: String, nd: Dictionary) -> void:
	if _dialogue_runner_ref != null and is_instance_valid(_dialogue_runner_ref):
		var bb := _dialogue_runner_ref.get("_bottom_bar") as Control
		if bb != null:
			bb.visible = false
		var sp := _dialogue_runner_ref.get("_stage_panel") as Control
		if sp != null:
			sp.visible = false
		var sb_v: Variant = _dialogue_runner_ref.get("_speech_bubble")
		if sb_v is Control and is_instance_valid(sb_v):
			if (sb_v as Control).has_method("hide_bubble"):
				(sb_v as Control).call("hide_bubble")
			(sb_v as Control).visible = false
	var spk_id := str(nd.get("speaker_id", "narrator"))
	var spk_name := str(nd.get("speaker_name", ""))
	if spk_id == "morris" and not ("镇长" in spk_name):
		spk_name = "镇长 " + spk_name
	elif spk_id == "mia" and not ("坊主" in spk_name):
		spk_name = "面包坊主 " + spk_name
	var txt := str(nd.get("text", ""))
	var expr := int(nd.get("expr_idx", 0))
	var fb_expr := int(nd.get("fallback_expr_idx", -1))
	if _resolve_portrait_texture(spk_id, expr) == null and fb_expr >= 0:
		expr = fb_expr
	show_dialogue(spk_name, spk_id, expr, txt, "按 [E / 空格] 继续")


func _on_runner_ended(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	hide_dialogue()


func _poll_bound_town_refs(dt: float = 0.0) -> void:
	if _player_ctrl_ref != null and is_instance_valid(_player_ctrl_ref):
		var pbody := _player_ctrl_ref.get("player_body") as Node3D
		if pbody != null and is_instance_valid(pbody):
			var in_int := false
			var is_seamless := false
			var room_title := ""
			var ftag := ""
			if _player_ctrl_ref.has_method("get_seamless_interior_state"):
				var ss := _player_ctrl_ref.call("get_seamless_interior_state") as Dictionary
				if bool(ss.get("in_seamless_interior", false)):
					in_int = true
					is_seamless = true
					room_title = str(ss.get("room_title", ""))
					var sf_idx := int(ss.get("floor_idx", -1))
					if sf_idx >= 0 and not ("1F" in room_title) and not ("2F" in room_title):
						ftag = "%dF" % [sf_idx + 1]
			if not is_seamless and _interaction_mgr_ref != null and is_instance_valid(_interaction_mgr_ref) and _interaction_mgr_ref.has_method("get_interaction_state"):
				var ist := _interaction_mgr_ref.call("get_interaction_state") as Dictionary
				in_int = bool(ist.get("in_interior", false))
				if in_int:
					room_title = str(_interaction_mgr_ref.get("_current_room_title"))
					var fidx := int(_interaction_mgr_ref.get("_active_floor_idx"))
					ftag = "%dF" % [fidx + 1]
			set_area_by_position(pbody.global_position, in_int, room_title, ftag)
			update_player_pose(pbody.global_position, pbody.rotation_degrees.y, float(_player_ctrl_ref.get("_cam_yaw_deg")), in_int)

	if _links_builder_ref != null and is_instance_valid(_links_builder_ref) and _links_builder_ref.has_method("get_current_stop_idx"):
		var cur_stop := int(_links_builder_ref.call("get_current_stop_idx"))
		if cur_stop != _elev_current_stop:
			set_elevator_current_stop(cur_stop)

	var shop_busy := _shop_ui_ref != null and is_instance_valid(_shop_ui_ref) and _shop_ui_ref.has_method("is_menu_open") and bool(_shop_ui_ref.call("is_menu_open"))
	if _interaction_mgr_ref != null and is_instance_valid(_interaction_mgr_ref):
		_npc_poll_accum += dt
		if dt <= 0.0 or _npc_poll_accum >= 0.12:
			_npc_poll_accum = 0.0
			var npcs_v: Variant = _interaction_mgr_ref.get("spawned_npcs")
			if npcs_v is Array:
				set_npc_markers(npcs_v as Array)
		var ap_v: Variant = _interaction_mgr_ref.get("_active_prompt")
		if not shop_busy and ap_v is Dictionary and not (ap_v as Dictionary).is_empty() and not _elev_open and not _dlg_open:
			show_interact_prompt(str((ap_v as Dictionary).get("label", "")))
		elif not _showcase_preview:
			hide_interact_prompt()
