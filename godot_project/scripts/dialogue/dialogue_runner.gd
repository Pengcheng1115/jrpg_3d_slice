extends CanvasLayer
class_name DialogueRunner

signal scene_started(scene_id: String)
signal node_displayed(scene_id: String, node_data: Dictionary)
signal choice_selected(node_id: String, choice_idx: int, flag_name: String, next_id: String)
signal battle_triggered(scene_id: String, trigger_node_id: String, resume_node_id: String)
signal paused_at_stop_node(scene_id: String, stop_node_id: String)
signal scene_completed(scene_id: String)
signal cg_state_changed(cg_id: String, active: bool)

const DIALOGUE_JSON_PRIMARY := "res://data/dialogue/act0_prologue.json"
const DIALOGUE_JSON_FALLBACK := "res://../data/dialogue/act0_prologue.json"
const THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const PORTRAIT_DIR := "res://assets/portraits"
const CURSOR_HAND_PATH := "res://assets/ui_round5/kit/cursor_hand.png"
const CURSOR_RIGHT_PATH := "res://assets/ui_round5/kit/cursor_menu_right.png"

const EXPR_LABELS := ["普通", "微笑", "惊讶", "生气", "悲伤", "坚定", "思考", "窘迫"]

const SPEAKER_TITLES := {
	"morris": "晨风镇镇长",
	"mia": "面包杂货铺",
	"aren": "少年剑士",
	"baron": "重装铁卫",
	"lina": "白魔导士",
	"kai": "北境游骑",
}

const PROLOGUE_CG_SPANS := [
	{
		"cg_id": "cg_p0_01_mia_charm",
		"title": "防风护符与蜜饼",
		"nodes": ["P0_S01_020a", "P0_S01_020b", "P0_S01_020c"],
	},
	{
		"cg_id": "cg_p0_02_wind_resonance",
		"title": "源初共鸣·晨风合击",
		"nodes": ["P0_S03_014", "P0_S03_015", "P0_S03_016", "P0_S03_017", "P0_S03_018"],
	},
	{
		"cg_id": "cg_p0_03_rock_bread_slime",
		"title": "坚果岩盐包一击必杀",
		"nodes": ["P0_S04_009", "P0_S04_010", "P0_S04_011", "P0_S04_012"],
	},
	{
		"cg_id": "cg_p0_04_orpheus_mural",
		"title": "五管风琴古雕 Orph-...",
		"nodes": ["P0_S04_020", "P0_S04_021", "P0_S04_022", "P0_S04_023", "P0_S04_024", "P0_S04_025"],
	},
	{
		"cg_id": "cg_p0_05_federal_gauge",
		"title": "联邦爆表压力表 4-09",
		"nodes": ["P0_S05_021", "P0_S05_022", "P0_S05_023", "P0_S05_024"],
	},
	{
		"cg_id": "cg_p0_06_kai_lightning_ambush",
		"title": "竖井雷矢·北境游骑",
		"nodes": ["P0_S06_003", "P0_S06_004", "P0_S06_005", "P0_S06_006", "P0_S06_007", "P0_S06_008", "P0_S06_009"],
	},
]

const TEXT_COLOR := Color("#2A1E1B")
const SPEAKER_COLOR := Color("#8A4B16")
const HINT_COLOR := Color("#6E553D")
const STAGE_COLOR := Color("#3E2D24")

var _scenes_by_id: Dictionary = {}
var _node_to_cg: Dictionary = {}
var _loaded: bool = false

var _actor_map: Dictionary = {}
var _camera: Node = null
var _player_node: Node = null
var _cg_overlay: EventCgOverlay = null
var _speech_bubble: FF9SpeechBubble = null

var _active: bool = false
var _waiting_choice: bool = false
var _current_scene_id: String = ""
var _scene_nodes: Dictionary = {}
var _current_node_id: String = ""
var _current_node: Dictionary = {}
var _stop_before_node_id: String = ""
var _active_cg_id: String = ""
var _active_render_mode: String = "none"

var _beat_step_idx: int = 0
var _beat_total_steps: int = 1
var _nodes_displayed_count: int = 0
var _opened_frame: int = -1
var _last_actor_node: Node = null

var _choice_idx: int = 0
var _choice_buttons: Array[Button] = []
var _choice_items: Array = []

var _portrait_cache: Dictionary = {}
var _placeholder_cache: Dictionary = {}
var _last_used_placeholder: bool = false
var _placeholder_hits: int = 0

# UI Nodes (Layer 22)
var _root: Control = null
var _bottom_bar: PanelContainer = null
var _bar_hbox: HBoxContainer = null
var _portrait_frame: PanelContainer = null
var _portrait_holder: Control = null
var _portrait_rect: TextureRect = null
var _placeholder_lbl: Label = null
var _bar_vbox: VBoxContainer = null
var _speaker_lbl: Label = null
var _page_lbl: Label = null
var _body_lbl: Label = null
var _hint_lbl: Label = null

var _stage_panel: PanelContainer = null
var _stage_vbox: VBoxContainer = null
var _stage_tag_lbl: Label = null
var _stage_body_lbl: Label = null
var _stage_hint_lbl: Label = null

var _choice_panel: PanelContainer = null
var _choice_vbox: VBoxContainer = null
var _choice_header_lbl: Label = null
var _choice_list_vbox: VBoxContainer = null
var _choice_cursor: TextureRect = null
var _cursor_pulse_time: float = 0.0


func _init() -> void:
	layer = 22
	visible = false
	_build_cg_lookup()


func _ready() -> void:
	_ensure_loaded()
	_build_ui()
	_apply_layout()
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_layout):
		vp.size_changed.connect(_apply_layout)


func _build_cg_lookup() -> void:
	_node_to_cg.clear()
	for span in PROLOGUE_CG_SPANS:
		var cg_id := str(span["cg_id"])
		var title := str(span["title"])
		for nid in (span["nodes"] as Array):
			_node_to_cg[str(nid)] = {"cg_id": cg_id, "title": title}


func _ensure_loaded() -> bool:
	if _loaded and not _scenes_by_id.is_empty():
		return true
	_scenes_by_id.clear()
	var raw_text := ""
	for candidate in [DIALOGUE_JSON_PRIMARY, DIALOGUE_JSON_FALLBACK]:
		var abs_path := ProjectSettings.globalize_path(candidate)
		if FileAccess.file_exists(abs_path):
			raw_text = FileAccess.get_file_as_string(abs_path)
			if not raw_text.is_empty():
				break
		elif FileAccess.file_exists(candidate):
			raw_text = FileAccess.get_file_as_string(candidate)
			if not raw_text.is_empty():
				break

	if raw_text.is_empty():
		push_error("[DialogueRunner] Failed to locate act0_prologue.json")
		return false

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_error("[DialogueRunner] Invalid JSON root in act0_prologue.json")
		return false

	var scenes: Variant = (parsed as Dictionary).get("scenes", [])
	if scenes is Array:
		for sc in (scenes as Array):
			if sc is Dictionary:
				var sid := str((sc as Dictionary).get("scene_id", ""))
				if not sid.is_empty():
					_scenes_by_id[sid] = sc
	_loaded = not _scenes_by_id.is_empty()
	return _loaded


func _on_ui_scale_changed(_new_scale: float) -> void:
	_apply_layout()


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		return clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return 1.25


func _resolve_theme() -> Theme:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_theme") is Theme:
		return gs.get("ui_theme") as Theme
	if ResourceLoader.exists(THEME_PATH):
		return ResourceLoader.load(THEME_PATH) as Theme
	return null


func _get_viewport_size_safe() -> Vector2:
	var vp := get_viewport()
	if vp != null:
		var r := vp.get_visible_rect().size
		if r.x > 100.0 and r.y > 100.0:
			return r
	return Vector2(1920.0, 1080.0)


func _load_cursor_texture() -> Texture2D:
	for path in [CURSOR_HAND_PATH, CURSOR_RIGHT_PATH]:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				return ImageTexture.create_from_image(img)
		if ResourceLoader.exists(path):
			var t := ResourceLoader.load(path) as Texture2D
			if t != null:
				return t
	return null


func _build_ui() -> void:
	if _root != null:
		return

	_root = Control.new()
	_root.name = "DialogueRunnerRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := _resolve_theme()
	if th != null:
		_root.theme = th
	add_child(_root)

	# 1. Compact Bottom Parchment Dialogue Bar (used in CG spans, unmapped speakers, and choice prompts)
	_bottom_bar = PanelContainer.new()
	_bottom_bar.name = "BottomDialogueBar"
	_bottom_bar.theme_type_variation = &"ParchmentCompact"
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_bottom_bar.visible = false
	_root.add_child(_bottom_bar)

	_bar_hbox = HBoxContainer.new()
	_bottom_bar.add_child(_bar_hbox)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.theme_type_variation = &"PortraitFramePanel"
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar_hbox.add_child(_portrait_frame)

	_portrait_holder = Control.new()
	_portrait_holder.clip_contents = true
	_portrait_frame.add_child(_portrait_holder)

	_portrait_rect = TextureRect.new()
	_portrait_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_holder.add_child(_portrait_rect)

	_placeholder_lbl = Label.new()
	_placeholder_lbl.theme_type_variation = &"TitleLabel"
	_placeholder_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_placeholder_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_placeholder_lbl.add_theme_color_override("font_color", SPEAKER_COLOR)
	_placeholder_lbl.visible = false
	_portrait_holder.add_child(_placeholder_lbl)

	_bar_vbox = VBoxContainer.new()
	_bar_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bar_hbox.add_child(_bar_vbox)

	var bar_hdr := HBoxContainer.new()
	_bar_vbox.add_child(bar_hdr)

	_speaker_lbl = Label.new()
	_speaker_lbl.theme_type_variation = &"TitleLabel"
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.add_theme_color_override("font_color", SPEAKER_COLOR)
	bar_hdr.add_child(_speaker_lbl)

	_page_lbl = Label.new()
	_page_lbl.theme_type_variation = &"HintLabel"
	_page_lbl.add_theme_color_override("font_color", HINT_COLOR)
	bar_hdr.add_child(_page_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_color_override("font_color", TEXT_COLOR)
	_bar_vbox.add_child(_body_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.theme_type_variation = &"HintLabel"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_lbl.add_theme_color_override("font_color", HINT_COLOR)
	_bar_vbox.add_child(_hint_lbl)

	# 2. Compact Bottom Stage Narration Panel (outside CG spans)
	_stage_panel = PanelContainer.new()
	_stage_panel.name = "BottomStagePanel"
	_stage_panel.theme_type_variation = &"ParchmentCompact"
	_stage_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage_panel.visible = false
	_root.add_child(_stage_panel)

	_stage_vbox = VBoxContainer.new()
	_stage_panel.add_child(_stage_vbox)

	var stage_hdr := HBoxContainer.new()
	_stage_vbox.add_child(stage_hdr)

	_stage_tag_lbl = Label.new()
	_stage_tag_lbl.theme_type_variation = &"HintLabel"
	_stage_tag_lbl.text = "◆ 旁白"
	_stage_tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_tag_lbl.add_theme_color_override("font_color", SPEAKER_COLOR)
	stage_hdr.add_child(_stage_tag_lbl)

	_stage_hint_lbl = Label.new()
	_stage_hint_lbl.theme_type_variation = &"HintLabel"
	_stage_hint_lbl.text = "按 [F / 空格] 继续"
	_stage_hint_lbl.add_theme_color_override("font_color", HINT_COLOR)
	stage_hdr.add_child(_stage_hint_lbl)

	_stage_body_lbl = Label.new()
	_stage_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stage_body_lbl.add_theme_color_override("font_color", STAGE_COLOR)
	_stage_vbox.add_child(_stage_body_lbl)

	# 3. Parchment Choice Panel + Wind-Feather Cursor
	_choice_panel = PanelContainer.new()
	_choice_panel.name = "DialogueChoicePanel"
	_choice_panel.theme_type_variation = &"ParchmentWindow"
	_choice_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_choice_panel.visible = false
	_root.add_child(_choice_panel)

	_choice_vbox = VBoxContainer.new()
	_choice_panel.add_child(_choice_vbox)

	_choice_header_lbl = Label.new()
	_choice_header_lbl.theme_type_variation = &"HintLabel"
	_choice_header_lbl.text = "◆ 请选择行动或回应"
	_choice_header_lbl.add_theme_color_override("font_color", SPEAKER_COLOR)
	_choice_vbox.add_child(_choice_header_lbl)

	_choice_list_vbox = VBoxContainer.new()
	_choice_vbox.add_child(_choice_list_vbox)

	_choice_cursor = TextureRect.new()
	_choice_cursor.name = "DialogueChoiceCursor"
	_choice_cursor.texture = _load_cursor_texture()
	_choice_cursor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_choice_cursor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_choice_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_cursor.visible = false
	_root.add_child(_choice_cursor)

	_apply_layout()


func _apply_layout() -> void:
	if _root == null:
		return
	var vp := _get_viewport_size_safe()
	var sc := _get_ui_scale()
	var max_bar_h := floorf(vp.y * 0.196) # Keep strictly <= 20% screen height

	# Clamp portrait size so the whole bottom dialogue bar stays <= 20% screen height
	var frame_pad := roundi(8.0 * clampf(sc, 0.9, 1.3))
	var panel_chrome_v := 36.0 # ParchmentCompact top+bottom content margin + border
	var max_port_px := maxi(64, int(max_bar_h - panel_chrome_v - frame_pad))
	var port_px := mini(roundi(112.0 * sc), max_port_px)

	var bar_w := minf(1140.0 * sc, vp.x - 96.0)
	var bar_h := minf(max_bar_h, float(port_px + frame_pad) + panel_chrome_v)
	var bottom_pad := clampf(14.0 * (vp.y / 1080.0), 10.0, 20.0)

	if _bottom_bar != null:
		_bottom_bar.custom_minimum_size = Vector2(bar_w, bar_h)
		_bottom_bar.size = Vector2(bar_w, bar_h)
		_bottom_bar.position = Vector2((vp.x - bar_w) * 0.5, vp.y - bar_h - bottom_pad)
	if _bar_hbox != null:
		_bar_hbox.add_theme_constant_override("separation", roundi(14.0 * sc))
	if _bar_vbox != null:
		_bar_vbox.add_theme_constant_override("separation", roundi(4.0 * sc))
	if _portrait_frame != null:
		_portrait_frame.custom_minimum_size = Vector2(port_px + frame_pad, port_px + frame_pad)
	if _portrait_holder != null:
		_portrait_holder.custom_minimum_size = Vector2(port_px, port_px)
	if _portrait_rect != null:
		_portrait_rect.custom_minimum_size = Vector2(port_px, port_px)
	if _placeholder_lbl != null:
		_placeholder_lbl.add_theme_font_size_override("font_size", roundi(13.0 * sc))
	if _speaker_lbl != null:
		_speaker_lbl.add_theme_font_size_override("font_size", roundi(20.0 * clampf(sc, 0.9, 1.45)))
	if _page_lbl != null:
		_page_lbl.add_theme_font_size_override("font_size", roundi(15.0 * clampf(sc, 0.9, 1.35)))
	if _body_lbl != null:
		var has_port := _portrait_frame != null and _portrait_frame.visible
		var body_min_w := maxf(360.0, bar_w - (float(port_px + frame_pad) + 96.0 if has_port else 72.0))
		_body_lbl.custom_minimum_size = Vector2(body_min_w, 0.0)
		_body_lbl.add_theme_font_size_override("font_size", roundi(20.0 * clampf(sc, 0.9, 1.4)))
	if _hint_lbl != null:
		_hint_lbl.add_theme_font_size_override("font_size", roundi(14.0 * clampf(sc, 0.9, 1.3)))
	if _bottom_bar != null:
		_bottom_bar.reset_size()
		var final_bar_h := minf(max_bar_h, maxf(bar_h, _bottom_bar.get_combined_minimum_size().y))
		_bottom_bar.size = Vector2(bar_w, final_bar_h)
		_bottom_bar.position = Vector2((vp.x - bar_w) * 0.5, vp.y - final_bar_h - bottom_pad)

	# Stage panel layout
	var stage_w := minf(920.0 * sc, vp.x - 140.0)
	if _stage_vbox != null:
		_stage_vbox.add_theme_constant_override("separation", roundi(5.0 * sc))
	if _stage_tag_lbl != null:
		_stage_tag_lbl.add_theme_font_size_override("font_size", roundi(16.0 * clampf(sc, 0.9, 1.35)))
	if _stage_hint_lbl != null:
		_stage_hint_lbl.add_theme_font_size_override("font_size", roundi(14.0 * clampf(sc, 0.9, 1.3)))
	if _stage_body_lbl != null:
		_stage_body_lbl.custom_minimum_size = Vector2(maxf(320.0, stage_w - 64.0), 0.0)
		_stage_body_lbl.add_theme_font_size_override("font_size", roundi(20.0 * clampf(sc, 0.9, 1.4)))
	if _stage_panel != null:
		_stage_panel.custom_minimum_size = Vector2(stage_w, 0.0)
		_stage_panel.reset_size()
		var sh := minf(vp.y * 0.16, maxf(_stage_panel.size.y, _stage_panel.get_combined_minimum_size().y))
		_stage_panel.size = Vector2(stage_w, sh)
		_stage_panel.position = Vector2((vp.x - stage_w) * 0.5, vp.y - _stage_panel.size.y - bottom_pad * 1.4)

	# Choice panel layout (floats cleanly right above bottom bar)
	var choice_w := minf(680.0 * sc, vp.x - 160.0)
	if _choice_vbox != null:
		_choice_vbox.add_theme_constant_override("separation", roundi(8.0 * sc))
	if _choice_header_lbl != null:
		_choice_header_lbl.add_theme_font_size_override("font_size", roundi(16.0 * clampf(sc, 0.9, 1.35)))
	if _choice_list_vbox != null:
		_choice_list_vbox.add_theme_constant_override("separation", roundi(8.0 * sc))
	for btn in _choice_buttons:
		if is_instance_valid(btn):
			btn.add_theme_font_size_override("font_size", roundi(19.0 * clampf(sc, 0.9, 1.38)))
			btn.custom_minimum_size = Vector2(choice_w - 72.0, roundi(42.0 * clampf(sc, 0.9, 1.35)))
	if _choice_panel != null:
		_choice_panel.custom_minimum_size = Vector2(choice_w, 0.0)
		_choice_panel.reset_size()
		var cp_sz := Vector2(maxf(choice_w, _choice_panel.size.x), _choice_panel.get_combined_minimum_size().y)
		_choice_panel.size = cp_sz
		var anchor_top := _bottom_bar.position.y if (_bottom_bar != null) else (vp.y - bar_h - bottom_pad)
		_choice_panel.position = Vector2((vp.x - cp_sz.x) * 0.5, anchor_top - cp_sz.y - 16.0 * clampf(sc, 0.9, 1.3))

	if _choice_cursor != null:
		_choice_cursor.size = Vector2(84.0, 29.0) * clampf(sc, 0.9, 1.35)
	_position_choice_cursor()


func _process(delta: float) -> void:
	if _waiting_choice and _choice_cursor != null and _choice_cursor.visible:
		_cursor_pulse_time += delta
		_position_choice_cursor()


func bind_actors(actor_map: Dictionary, cam: Node = null, player_node: Node = null) -> void:
	_actor_map = actor_map.duplicate()
	_camera = cam if (cam != null and is_instance_valid(cam)) else null
	if player_node != null and is_instance_valid(player_node):
		_player_node = player_node
	if _speech_bubble != null:
		_speech_bubble.update_camera(_camera)
		if _player_node != null:
			_speech_bubble.set_player_node(_player_node)


func bind_cg_overlay(overlay: EventCgOverlay) -> void:
	if _cg_overlay != null and _cg_overlay != overlay:
		if _cg_overlay.is_connected("cg_hud_toggled", Callable(self, "_on_cg_hud_toggled")):
			_cg_overlay.disconnect("cg_hud_toggled", Callable(self, "_on_cg_hud_toggled"))
	_cg_overlay = overlay
	if _cg_overlay != null and not _cg_overlay.is_connected("cg_hud_toggled", Callable(self, "_on_cg_hud_toggled")):
		_cg_overlay.connect("cg_hud_toggled", Callable(self, "_on_cg_hud_toggled"))


func bind_speech_bubble(bubble: FF9SpeechBubble) -> void:
	_speech_bubble = bubble
	if _speech_bubble != null:
		if _camera != null:
			_speech_bubble.update_camera(_camera)
		if _player_node != null:
			_speech_bubble.set_player_node(_player_node)


func _on_cg_hud_toggled(hidden: bool) -> void:
	if not _active or _active_cg_id.is_empty():
		return
	if _bottom_bar != null:
		_bottom_bar.visible = (not hidden) and (_active_render_mode == "cg_bottom_bar")
	if _choice_panel != null and _waiting_choice:
		_choice_panel.visible = not hidden
	if _choice_cursor != null and _waiting_choice:
		_choice_cursor.visible = not hidden


func start_scene(scene_id: String, start_node_id: String = "", stop_before_node_id: String = "") -> bool:
	if not _ensure_loaded():
		return false
	if not _scenes_by_id.has(scene_id):
		push_warning("[DialogueRunner] Unknown scene_id: " + scene_id)
		return false

	var sc: Dictionary = _scenes_by_id[scene_id]
	var nodes_arr: Variant = sc.get("nodes", [])
	if not (nodes_arr is Array) or (nodes_arr as Array).is_empty():
		push_warning("[DialogueRunner] Empty nodes for scene_id: " + scene_id)
		return false

	_reset_actor_expression()
	_hide_all_ui()

	_scene_nodes.clear()
	var first_id := ""
	for n in (nodes_arr as Array):
		if n is Dictionary:
			var nid := str((n as Dictionary).get("id", ""))
			if not nid.is_empty():
				if first_id.is_empty():
					first_id = nid
				_scene_nodes[nid] = n

	var entry_id := first_id if start_node_id.is_empty() else start_node_id
	if not _scene_nodes.has(entry_id):
		push_warning("[DialogueRunner] Start node '%s' not found in scene '%s'" % [entry_id, scene_id])
		return false

	_current_scene_id = scene_id
	_stop_before_node_id = stop_before_node_id
	_active = true
	_waiting_choice = false
	_current_node_id = ""
	_current_node = {}
	_beat_step_idx = 0
	_beat_total_steps = _estimate_beat_length(entry_id, stop_before_node_id)
	_opened_frame = Engine.get_process_frames()
	visible = true

	scene_started.emit(scene_id)
	_present_node(entry_id)
	return true


func _estimate_beat_length(entry_id: String, stop_before_id: String) -> int:
	var count := 0
	var cur := entry_id
	var visited := {}
	while not cur.is_empty() and cur != "END_SCENE" and cur != stop_before_id:
		if visited.has(cur) or not _scene_nodes.has(cur):
			break
		visited[cur] = true
		var nd: Dictionary = _scene_nodes[cur]
		var ntype := str(nd.get("type", "line"))
		if ntype == "battle_trigger":
			break
		count += 1
		if ntype == "choice":
			var chs: Array = nd.get("choices", [])
			cur = str((chs[0] as Dictionary).get("next_id", "END_SCENE")) if not chs.is_empty() else "END_SCENE"
		else:
			cur = str(nd.get("next_id", "END_SCENE"))
	return maxi(1, count)


func _present_node(node_id: String) -> void:
	if node_id.is_empty() or node_id == "END_SCENE":
		var finished_sid := _current_scene_id
		stop_dialogue(true)
		scene_completed.emit(finished_sid)
		return

	if not _stop_before_node_id.is_empty() and node_id == _stop_before_node_id:
		var paused_sid := _current_scene_id
		var stop_id := _stop_before_node_id
		stop_dialogue(true)
		paused_at_stop_node.emit(paused_sid, stop_id)
		return

	if not _scene_nodes.has(node_id):
		push_warning("[DialogueRunner] Missing node '%s' in scene '%s'" % [node_id, _current_scene_id])
		var err_sid := _current_scene_id
		stop_dialogue(true)
		scene_completed.emit(err_sid)
		return

	var nd: Dictionary = _scene_nodes[node_id]
	var ntype := str(nd.get("type", "line"))

	if ntype == "battle_trigger":
		var trig_sid := _current_scene_id
		var resume_id := str(nd.get("next_id", "END_SCENE"))
		stop_dialogue(true)
		battle_triggered.emit(trig_sid, node_id, resume_id)
		return

	_current_node_id = node_id
	_current_node = nd
	_waiting_choice = (ntype == "choice")
	_nodes_displayed_count += 1

	_update_cg_for_node(node_id)

	var speaker_id := str(nd.get("speaker_id", "narrator"))
	var speaker_name := str(nd.get("speaker_name", ""))
	var speaker_title := str(SPEAKER_TITLES.get(speaker_id, ""))
	var text := str(nd.get("text", ""))
	var expr_idx := int(nd.get("expr_idx", 0))
	var fallback_expr := int(nd.get("fallback_expr_idx", -1))

	if ntype == "choice":
		_render_choice_node(nd, speaker_id, speaker_name, speaker_title, text, expr_idx, fallback_expr)
	elif not _active_cg_id.is_empty():
		_render_cg_bottom_bar(ntype, speaker_id, speaker_name, speaker_title, text, expr_idx, fallback_expr)
	elif ntype == "stage":
		_render_stage_bar(text)
	else:
		var actor_node := _get_valid_actor(speaker_id)
		if actor_node != null and _speech_bubble != null:
			_render_overhead_bubble(actor_node, speaker_id, speaker_name, speaker_title, text, expr_idx, fallback_expr)
		else:
			_render_unmapped_bottom_bar(speaker_id, speaker_name, speaker_title, text, expr_idx, fallback_expr)

	_beat_step_idx += 1
	_play_sfx("dialogue_pop")
	node_displayed.emit(_current_scene_id, nd.duplicate(true))


func _update_cg_for_node(node_id: String) -> void:
	var span: Dictionary = _node_to_cg.get(node_id, {})
	var next_cg_id := str(span.get("cg_id", ""))
	var next_cg_title := str(span.get("title", ""))

	if next_cg_id == _active_cg_id:
		return

	if not _active_cg_id.is_empty():
		var prev_cg := _active_cg_id
		_active_cg_id = ""
		if _cg_overlay != null:
			_cg_overlay.hide_cg(not next_cg_id.is_empty())
		cg_state_changed.emit(prev_cg, false)

	if not next_cg_id.is_empty():
		_active_cg_id = next_cg_id
		if _cg_overlay != null:
			_cg_overlay.show_cg(next_cg_id, next_cg_title)
		else:
			var gs := get_node_or_null("/root/GameState")
			if gs != null and gs.has_method("unlock_cg"):
				gs.call("unlock_cg", next_cg_id)
		cg_state_changed.emit(next_cg_id, true)


func _get_valid_actor(speaker_id: String) -> Node:
	if not _actor_map.has(speaker_id):
		return null
	var v: Variant = _actor_map[speaker_id]
	if (v is Node3D or v is Node2D) and is_instance_valid(v):
		return v as Node
	return null


func _reset_actor_expression() -> void:
	if _last_actor_node != null and is_instance_valid(_last_actor_node):
		if _last_actor_node is Node3D:
			MaterialStylizer.set_face_expression(_last_actor_node, 0)
	_last_actor_node = null


func _hide_all_ui() -> void:
	if _speech_bubble != null:
		_speech_bubble.hide_bubble()
	if _bottom_bar != null:
		_bottom_bar.visible = false
	if _stage_panel != null:
		_stage_panel.visible = false
	if _choice_panel != null:
		_choice_panel.visible = false
	if _choice_cursor != null:
		_choice_cursor.visible = false
	_active_render_mode = "none"


func _render_overhead_bubble(actor_node: Node, speaker_id: String, speaker_name: String, speaker_title: String, text: String, expr_idx: int, fallback_expr: int) -> void:
	_bottom_bar.visible = false
	_stage_panel.visible = false
	_choice_panel.visible = false
	_choice_cursor.visible = false
	_active_render_mode = "overhead_bubble"

	if _last_actor_node != null and _last_actor_node != actor_node:
		_reset_actor_expression()
	_last_actor_node = actor_node
	if actor_node is Node3D:
		var face_e := clampi(expr_idx, 0, 3) if expr_idx <= 3 else clampi(maxi(fallback_expr, 0), 0, 3)
		MaterialStylizer.set_face_expression(actor_node, face_e)
	elif actor_node is Node2D:
		if actor_node != _player_node and _player_node is Node2D and is_instance_valid(_player_node) and actor_node.has_method("set_facing_right"):
			var tree := get_tree()
			var cs := tree.current_scene if tree != null else null
			var in_battle := cs != null and ("battle" in cs.name.to_lower() or "battle" in str(cs.scene_file_path).to_lower())
			if not in_battle:
				var dx := (_player_node as Node2D).global_position.x - (actor_node as Node2D).global_position.x
				if absf(dx) > 4.0:
					actor_node.call("set_facing_right", dx >= 0.0, false)

	_speech_bubble.show_line(
		actor_node,
		_camera,
		speaker_id,
		speaker_name,
		speaker_title,
		text,
		expr_idx,
		_beat_step_idx,
		_beat_total_steps,
		_player_node,
		fallback_expr
	)
	_last_used_placeholder = _speech_bubble.last_used_placeholder
	if _last_used_placeholder:
		_placeholder_hits += 1


func _populate_bottom_bar(show_portrait: bool, speaker_id: String, speaker_name: String, speaker_title: String, text: String, expr_idx: int, fallback_expr: int, custom_hint: String = "") -> void:
	_portrait_frame.visible = show_portrait
	if show_portrait:
		var clamped_expr := clampi(expr_idx, 0, 7)
		var tex := _load_portrait_texture(speaker_id, clamped_expr)
		if tex == null and fallback_expr >= 0:
			var clamped_fb := clampi(fallback_expr, 0, 3)
			if clamped_fb != clamped_expr:
				tex = _load_portrait_texture(speaker_id, clamped_fb)
		if tex != null:
			_last_used_placeholder = false
			_portrait_rect.texture = tex
			_placeholder_lbl.visible = false
		else:
			_last_used_placeholder = true
			_placeholder_hits += 1
			_portrait_rect.texture = _get_placeholder_texture(speaker_id, clamped_expr)
			_placeholder_lbl.text = "%s · %s" % [speaker_name.left(2), EXPR_LABELS[clamped_expr]]
			_placeholder_lbl.visible = true
		_speaker_lbl.text = "%s · %s" % [speaker_name, speaker_title] if not speaker_title.is_empty() else speaker_name
	else:
		_speaker_lbl.text = "◆ %s" % (speaker_name if not speaker_name.is_empty() else "旁白")

	_page_lbl.text = "%d / %d" % [_beat_step_idx + 1, _beat_total_steps]
	_page_lbl.visible = _beat_total_steps > 0
	_body_lbl.text = text
	if not custom_hint.is_empty():
		_hint_lbl.text = custom_hint
	else:
		_hint_lbl.text = "按 [F / 空格] 结束对话" if (_beat_step_idx + 1 >= _beat_total_steps) else "按 [F / 空格] 继续"


func _render_cg_bottom_bar(ntype: String, speaker_id: String, speaker_name: String, speaker_title: String, text: String, expr_idx: int, fallback_expr: int) -> void:
	_reset_actor_expression()
	if _speech_bubble != null:
		_speech_bubble.hide_bubble()
	_stage_panel.visible = false
	_choice_panel.visible = false
	_choice_cursor.visible = false
	_active_render_mode = "cg_bottom_bar"

	_populate_bottom_bar(ntype == "line", speaker_id, speaker_name, speaker_title, text, expr_idx, fallback_expr)
	_apply_layout()
	var hud_hidden := _cg_overlay != null and _cg_overlay.is_hud_hidden_for_cg()
	_bottom_bar.visible = not hud_hidden


func _render_unmapped_bottom_bar(speaker_id: String, speaker_name: String, speaker_title: String, text: String, expr_idx: int, fallback_expr: int) -> void:
	_reset_actor_expression()
	if _speech_bubble != null:
		_speech_bubble.hide_bubble()
	_stage_panel.visible = false
	_choice_panel.visible = false
	_choice_cursor.visible = false
	_active_render_mode = "unmapped_bottom_bar"

	_populate_bottom_bar(true, speaker_id, speaker_name, speaker_title, text, expr_idx, fallback_expr)
	_apply_layout()
	_bottom_bar.visible = true


func _render_stage_bar(text: String) -> void:
	_reset_actor_expression()
	if _speech_bubble != null:
		_speech_bubble.hide_bubble()
	_bottom_bar.visible = false
	_choice_panel.visible = false
	_choice_cursor.visible = false
	_active_render_mode = "stage_bar"

	_stage_body_lbl.text = text
	_stage_hint_lbl.text = "按 [F / 空格] 结束" if (_beat_step_idx + 1 >= _beat_total_steps) else "按 [F / 空格] 继续"
	_stage_panel.visible = true
	_apply_layout()


func _render_choice_node(nd: Dictionary, speaker_id: String, speaker_name: String, speaker_title: String, text: String, expr_idx: int, fallback_expr: int) -> void:
	_reset_actor_expression()
	if _speech_bubble != null:
		_speech_bubble.hide_bubble()
	_stage_panel.visible = false
	_active_render_mode = "choice_ui"

	_populate_bottom_bar(true, speaker_id, speaker_name, speaker_title, text, expr_idx, fallback_expr, "[W/S] 选择  ·  [F/空格/点击] 确认")
	_bottom_bar.visible = true

	for ch in _choice_list_vbox.get_children():
		ch.queue_free()
	_choice_buttons.clear()
	_choice_items = (nd.get("choices", []) as Array).duplicate(true)
	_choice_idx = 0

	for i in range(_choice_items.size()):
		var ch_dict: Dictionary = _choice_items[i]
		var btn := Button.new()
		btn.name = "ChoiceBtn_%d" % i
		btn.theme_type_variation = &"CommandButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%d. %s" % [i + 1, str(ch_dict.get("label", ""))]
		btn.mouse_entered.connect(_on_choice_hovered.bind(i))
		btn.pressed.connect(_on_choice_pressed.bind(i))
		_choice_list_vbox.add_child(btn)
		_choice_buttons.append(btn)

	_choice_panel.visible = true
	_choice_cursor.visible = not _choice_buttons.is_empty()
	_apply_layout()
	_update_choice_selection_visuals()
	_position_choice_cursor.call_deferred()


func _on_choice_hovered(idx: int) -> void:
	if not _waiting_choice or idx == _choice_idx:
		return
	_choice_idx = idx
	_play_sfx("cursor_move")
	_update_choice_selection_visuals()
	_position_choice_cursor()


func _on_choice_pressed(idx: int) -> void:
	if not _waiting_choice:
		return
	_confirm_choice(idx)


func _move_choice_cursor(delta_idx: int) -> void:
	if _choice_buttons.is_empty():
		return
	var next_idx := posmod(_choice_idx + delta_idx, _choice_buttons.size())
	if next_idx != _choice_idx:
		_choice_idx = next_idx
		_play_sfx("cursor_move")
		_update_choice_selection_visuals()
		_position_choice_cursor()


func _update_choice_selection_visuals() -> void:
	var th := _resolve_theme()
	var sb_selected: StyleBox = th.get_stylebox("hover", &"Button") if (th != null and th.has_stylebox("hover", &"Button")) else null
	for i in range(_choice_buttons.size()):
		var btn := _choice_buttons[i]
		if not is_instance_valid(btn):
			continue
		if i == _choice_idx:
			if sb_selected != null:
				btn.add_theme_stylebox_override("normal", sb_selected)
			btn.add_theme_color_override("font_color", Color("#5E2804"))
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.add_theme_color_override("font_color", TEXT_COLOR)


func _position_choice_cursor() -> void:
	if not _waiting_choice or _choice_cursor == null or _choice_buttons.is_empty():
		return
	if _choice_idx < 0 or _choice_idx >= _choice_buttons.size():
		return
	var btn := _choice_buttons[_choice_idx]
	if not is_instance_valid(btn) or not btn.is_visible_in_tree():
		return
	var sc := clampf(_get_ui_scale(), 0.9, 1.35)
	var rect := btn.get_global_rect()
	if rect.size.x < 4.0:
		return
	var bob_x := sin(_cursor_pulse_time * 5.2) * 3.5 * sc
	var bob_y := sin(_cursor_pulse_time * 3.1) * 1.6 * sc
	_choice_cursor.global_position = Vector2(
		rect.position.x - _choice_cursor.size.x + 14.0 * sc + bob_x,
		rect.position.y + (rect.size.y - _choice_cursor.size.y) * 0.5 + bob_y
	)


func _confirm_choice(idx: int) -> void:
	if not _active or not _waiting_choice or _choice_items.is_empty():
		return
	var chosen_idx := clampi(idx, 0, _choice_items.size() - 1)
	var ch_dict: Dictionary = _choice_items[chosen_idx]
	var flag_name := str(ch_dict.get("set_flag", ""))
	var next_id := str(ch_dict.get("next_id", "END_SCENE"))
	var prev_node_id := _current_node_id

	if not flag_name.is_empty():
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			if gs.has_method("set_story_flag"):
				gs.call("set_story_flag", flag_name, true)
			elif gs.get("story_flags") is Dictionary:
				var flags: Dictionary = gs.get("story_flags")
				flags[flag_name] = true

	_play_sfx("confirm")
	_waiting_choice = false
	_choice_panel.visible = false
	_choice_cursor.visible = false
	_choice_buttons.clear()
	_choice_items.clear()

	choice_selected.emit(prev_node_id, chosen_idx, flag_name, next_id)
	_present_node(next_id)


func advance_or_confirm() -> void:
	if not _active:
		return
	if _waiting_choice:
		_confirm_choice(_choice_idx)
	else:
		var next_id := str(_current_node.get("next_id", "END_SCENE"))
		_present_node(next_id)


func auto_advance_step(preferred_choice_idx: int = 0) -> Dictionary:
	if not _active:
		return {
			"active": false,
			"scene_id": _current_scene_id,
			"node_id": "",
			"type": "inactive",
			"waiting_choice": false,
			"cg_id": _active_cg_id,
			"last_used_placeholder": _last_used_placeholder,
			"placeholder_hits": _placeholder_hits,
		}

	if _waiting_choice:
		_confirm_choice(preferred_choice_idx)
	else:
		advance_or_confirm()

	return {
		"active": _active,
		"scene_id": _current_scene_id,
		"node_id": _current_node_id,
		"type": str(_current_node.get("type", "")) if _active else "stopped",
		"waiting_choice": _waiting_choice,
		"cg_id": _active_cg_id,
		"last_used_placeholder": _last_used_placeholder,
		"placeholder_hits": _placeholder_hits,
	}


func is_active() -> bool:
	return _active


func is_waiting_choice() -> bool:
	return _active and _waiting_choice


func get_current_node_id() -> String:
	return _current_node_id if _active else ""


func get_active_cg_id() -> String:
	return _active_cg_id


func stop_dialogue(hide_cg_too: bool = true) -> void:
	_reset_actor_expression()
	_hide_all_ui()
	if hide_cg_too and not _active_cg_id.is_empty():
		var prev_cg := _active_cg_id
		_active_cg_id = ""
		if _cg_overlay != null:
			_cg_overlay.hide_cg()
		cg_state_changed.emit(prev_cg, false)
	_active = false
	_waiting_choice = false
	_current_node_id = ""
	_current_node = {}
	_choice_buttons.clear()
	_choice_items.clear()
	visible = false


func get_debug_snapshot() -> Dictionary:
	return {
		"active": _active,
		"scene_id": _current_scene_id,
		"node_id": _current_node_id,
		"node_type": str(_current_node.get("type", "")) if _active else "",
		"speaker_id": str(_current_node.get("speaker_id", "")) if _active else "",
		"expr_idx": int(_current_node.get("expr_idx", -1)) if _active else -1,
		"waiting_choice": _waiting_choice,
		"choice_count": _choice_items.size() if _waiting_choice else 0,
		"choice_idx": _choice_idx if _waiting_choice else -1,
		"active_cg_id": _active_cg_id,
		"cg_hud_hidden": _cg_overlay.is_hud_hidden_for_cg() if _cg_overlay != null else false,
		"render_mode": _active_render_mode,
		"last_used_placeholder": _last_used_placeholder,
		"used_placeholder": _last_used_placeholder,
		"portrait_placeholder_used": _last_used_placeholder,
		"placeholder_hits": _placeholder_hits,
		"placeholder_count": _placeholder_hits,
		"nodes_displayed": _nodes_displayed_count,
	}


func _play_sfx(key: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", key, 0.02, -1.0)


func _is_audio_overlay_open() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for node in tree.get_nodes_in_group("windbell_audio_overlay"):
		if is_instance_valid(node) and node.has_method("is_open") and bool(node.call("is_open")):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not _active or _is_audio_overlay_open():
		return
	if Engine.get_process_frames() == _opened_frame:
		return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		# Allow global audio overlay & CG [Tab] toggle shortcuts to pass through cleanly
		if kev.keycode in [KEY_M, KEY_F10, KEY_TAB]:
			return

		if _cg_overlay != null and _cg_overlay.is_cg_visible() and _cg_overlay.is_hud_hidden_for_cg():
			return

		if _waiting_choice:
			if kev.keycode in [KEY_W, KEY_UP]:
				_move_choice_cursor(-1)
				get_viewport().set_input_as_handled()
			elif kev.keycode in [KEY_S, KEY_DOWN]:
				_move_choice_cursor(1)
				get_viewport().set_input_as_handled()
			elif kev.keycode in [KEY_F, KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				_confirm_choice(_choice_idx)
				get_viewport().set_input_as_handled()
			return

		if kev.keycode in [KEY_F, KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] or event.is_action_pressed("interact"):
			advance_or_confirm()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if _cg_overlay != null and _cg_overlay.is_cg_visible() and _cg_overlay.is_hud_hidden_for_cg():
			return
		if _waiting_choice:
			# Let ChoiceBtn signals handle button clicks; ignore clicks outside buttons so choices are never skipped
			return
		advance_or_confirm()
		get_viewport().set_input_as_handled()


func _load_portrait_texture(speaker_id: String, expr_idx: int) -> Texture2D:
	var key := "%s_%d" % [speaker_id, expr_idx]
	if _portrait_cache.has(key):
		return _portrait_cache[key] as Texture2D

	var res_path := "%s/%s.png" % [PORTRAIT_DIR, key]
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_portrait_cache[key] = tex
			return tex
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path) as Texture2D
		if loaded != null:
			_portrait_cache[key] = loaded
			return loaded
	return null


func _get_placeholder_texture(speaker_id: String, expr_idx: int) -> Texture2D:
	var key := "%s_%d" % [speaker_id, expr_idx]
	if _placeholder_cache.has(key):
		return _placeholder_cache[key] as Texture2D

	var palette := {
		"morris": [Color("#3A4F68"), Color("#C9B08A")],
		"mia": [Color("#6B3E47"), Color("#E69C6B")],
		"aren": [Color("#2E5077"), Color("#B46230")],
		"lina": [Color("#4D3E69"), Color("#E9C46A")],
		"baron": [Color("#4B4742"), Color("#8F9BA6")],
		"kai": [Color("#36495E"), Color("#84BCE0")],
		"narrator": [Color("#4B3C32"), Color("#C8A878")],
	}
	var cols: Array = palette.get(speaker_id, [Color("#3A322B"), Color("#C8A878")])
	var bg_col: Color = cols[0]
	var accent: Color = cols[1]
	var skin := Color("#F6D5BC")

	var sz := 112
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.44)
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(x + 0.5, y + 0.5)
			var grad_t := float(y) / float(sz)
			var c := bg_col.lerp(bg_col.darkened(0.35), grad_t)
			var sb_dist := Vector2((p.x - sz * 0.5) / 34.0, (p.y - sz * 0.86) / 24.0).length()
			if sb_dist < 1.0:
				c = accent
			var h_dist := p.distance_to(center) / 22.0
			if h_dist < 1.0:
				c = skin
			var crown := Vector2((p.x - sz * 0.5) / 24.0, (p.y - sz * 0.30) / 14.0).length()
			if crown < 1.0:
				c = accent.darkened(0.18)
			img.set_pixel(x, y, c)

	var tex := ImageTexture.create_from_image(img)
	_placeholder_cache[key] = tex
	return tex
