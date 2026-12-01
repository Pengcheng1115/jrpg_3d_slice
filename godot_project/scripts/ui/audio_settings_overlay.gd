extends CanvasLayer
class_name AudioSettingsOverlay

signal panel_opened
signal panel_closed

const THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const FONT_REG_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_MED_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"

const BUS_DEFS := [
	{"id": "Master", "label": "主音量 (Master)"},
	{"id": "BGM", "label": "背景音乐 (BGM)"},
	{"id": "SFX", "label": "战斗与界面音效 (SFX)"},
	{"id": "Ambient", "label": "环境与空间声景 (Ambient)"},
]

const AUDITION_TRACKS := [
	{"key": "title", "label": "♪ 标题：晨风序曲 (Title)"},
	{"key": "town", "label": "♪ 城镇：晨风镇广场 (Town)"},
	{"key": "field", "label": "♪ 原野：镇外青翠草原 (Field)"},
	{"key": "battle_normal", "label": "♪ 战斗：草原遭遇战 (Battle)"},
	{"key": "battle_boss", "label": "♪ 首领：巨像决战 (Boss)"},
	{"key": "victory", "label": "♪ 胜利：凯旋号角 (Victory · 单次)"},
	{"key": "game_over", "label": "♪ 战败：微光挽歌 (Game Over · 单次)"},
]

var _root: Control = null
var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _now_playing_lbl: Label = null
var _sliders: Dictionary = {}      # bus_id -> HSlider
var _pct_labels: Dictionary = {}   # bus_id -> Label
var _audition_btns: Dictionary = {} # key -> Button
var _credits_vbox: VBoxContainer = null
var _is_open: bool = false
var _syncing_sliders: bool = false


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("windbell_audio_overlay")
	visible = false
	_build_ui()
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_signal("bgm_changed") and not am.is_connected("bgm_changed", Callable(self, "_on_bgm_changed")):
			am.connect("bgm_changed", Callable(self, "_on_bgm_changed"))
		if am.has_signal("bus_volume_changed") and not am.is_connected("bus_volume_changed", Callable(self, "_on_bus_volume_changed")):
			am.connect("bus_volume_changed", Callable(self, "_on_bus_volume_changed"))


func is_open() -> bool:
	return _is_open


func open_panel() -> void:
	if _panel == null:
		_build_ui()
	_sync_from_audio_manager()
	_refresh_credits()
	_apply_layout()
	_is_open = true
	visible = true
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", "menu_open", 0.02, -1.0)
	panel_opened.emit()


func close_panel() -> void:
	if not _is_open and not visible:
		return
	_is_open = false
	visible = false
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", "cancel", 0.02, -1.5)
	panel_closed.emit()


func toggle_panel() -> void:
	if _is_open:
		close_panel()
	else:
		open_panel()


func _unhandled_input(event: InputEvent) -> void:
	# Fallback shortcut ONLY if AudioManager autoload isn't present in scene tree
	if get_node_or_null("/root/AudioManager") != null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_M or kev.keycode == KEY_F10:
			toggle_panel()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_ESCAPE and _is_open:
			close_panel()
			get_viewport().set_input_as_handled()


func _on_ui_scale_changed(_new_scale: float) -> void:
	_apply_layout()


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		return clampf(float(gs.get("ui_scale")), 0.85, 1.50)
	return 1.25


func _resolve_theme() -> Theme:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_theme") is Theme:
		return gs.get("ui_theme") as Theme
	if ResourceLoader.exists(THEME_PATH):
		var t := ResourceLoader.load(THEME_PATH) as Theme
		if t != null:
			return t
	return Theme.new()


func _build_ui() -> void:
	if _root != null:
		return

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = _resolve_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.08, 0.06, 0.05, 0.56)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close_panel()
	)
	_root.add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.name = "AudioSettingsModal"
	_panel.theme_type_variation = &"ParchmentWindow"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_panel)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 12)
	_panel.add_child(outer_vbox)

	# Header Row
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	outer_vbox.add_child(header)

	var title_lbl := Label.new()
	title_lbl.theme_type_variation = &"TitleLabel"
	title_lbl.text = "晨风镇物语 · 音频设置、曲目试听与开源署名"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.theme_type_variation = &"SubCommandButton"
	close_btn.text = "关闭 [M / F10 / Esc]"
	close_btn.pressed.connect(close_panel)
	header.add_child(close_btn)

	var sep := HSeparator.new()
	outer_vbox.add_child(sep)

	# Main 2-column content
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 20)
	outer_vbox.add_child(body_hbox)

	# Left column: 4 Bus Sliders + 7 BGM Audition Buttons
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.95
	left_col.add_theme_constant_override("separation", 10)
	body_hbox.add_child(left_col)

	var sec_bus := Label.new()
	sec_bus.theme_type_variation = &"TitleLabel"
	sec_bus.add_theme_font_size_override("font_size", 20)
	sec_bus.text = "一、四总线音量控制 (Master / BGM / SFX / Ambient)"
	left_col.add_child(sec_bus)

	var bus_card := PanelContainer.new()
	bus_card.theme_type_variation = &"ParchmentCompact"
	left_col.add_child(bus_card)

	var bus_vbox := VBoxContainer.new()
	bus_vbox.add_theme_constant_override("separation", 8)
	bus_card.add_child(bus_vbox)

	for bdef in BUS_DEFS:
		var bid: String = bdef["id"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		bus_vbox.add_child(row)

		var lbl := Label.new()
		lbl.text = bdef["label"]
		lbl.custom_minimum_size = Vector2(210, 0)
		lbl.add_theme_font_size_override("font_size", 18)
		row.add_child(lbl)

		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.02
		slider.value = 1.0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(160, 26)
		slider.value_changed.connect(_on_slider_changed.bind(bid))
		slider.drag_ended.connect(_on_slider_drag_ended.bind(bid))
		row.add_child(slider)
		_sliders[bid] = slider

		var pct := Label.new()
		pct.theme_type_variation = &"NumericLabel"
		pct.custom_minimum_size = Vector2(56, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pct.text = "100%"
		row.add_child(pct)
		_pct_labels[bid] = pct

	var sec_bgm := Label.new()
	sec_bgm.theme_type_variation = &"TitleLabel"
	sec_bgm.add_theme_font_size_override("font_size", 20)
	sec_bgm.text = "二、原声 BGM 试听（双碟等功率交叉淡入淡出）"
	left_col.add_child(sec_bgm)

	_now_playing_lbl = Label.new()
	_now_playing_lbl.theme_type_variation = &"HintLabel"
	_now_playing_lbl.add_theme_font_size_override("font_size", 17)
	_now_playing_lbl.add_theme_color_override("font_color", Color("#7A4B1E"))
	_now_playing_lbl.text = "当前曲目：—"
	left_col.add_child(_now_playing_lbl)

	var bgm_grid := GridContainer.new()
	bgm_grid.columns = 2
	bgm_grid.add_theme_constant_override("h_separation", 8)
	bgm_grid.add_theme_constant_override("v_separation", 8)
	left_col.add_child(bgm_grid)

	for tr in AUDITION_TRACKS:
		var tkey: String = tr["key"]
		var btn := Button.new()
		btn.theme_type_variation = &"SubCommandButton"
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = tr["label"]
		btn.pressed.connect(_on_audition_pressed.bind(tkey))
		bgm_grid.add_child(btn)
		_audition_btns[tkey] = btn

	var stop_btn := Button.new()
	stop_btn.theme_type_variation = &"SubCommandButton"
	stop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stop_btn.text = "■ 停止音乐 (Stop BGM)"
	stop_btn.pressed.connect(_on_stop_bgm_pressed)
	bgm_grid.add_child(stop_btn)

	# Right column: Scrollable CC-BY / CC0 Audio Credits Panel
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.05
	right_col.add_theme_constant_override("separation", 8)
	body_hbox.add_child(right_col)

	var sec_cred := Label.new()
	sec_cred.theme_type_variation = &"TitleLabel"
	sec_cred.add_theme_font_size_override("font_size", 20)
	sec_cred.text = "三、开源音频署名与授权清单 (CC-BY / CC0)"
	right_col.add_child(sec_cred)

	var cred_frame := PanelContainer.new()
	cred_frame.theme_type_variation = &"ParchmentCompact"
	cred_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(cred_frame)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cred_frame.add_child(scroll)

	_credits_vbox = VBoxContainer.new()
	_credits_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_credits_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_credits_vbox)

	_apply_layout()


func _apply_layout() -> void:
	if _panel == null:
		return
	var vp_size := Vector2(1920.0, 1080.0)
	var vp := get_viewport()
	if vp != null:
		var r := vp.get_visible_rect().size
		if r.x > 100.0 and r.y > 100.0:
			vp_size = r
	var sc := _get_ui_scale()
	var base_w := 1040.0 * sc
	var base_h := 650.0 * sc
	var modal_w := minf(base_w, vp_size.x - 48.0)
	var modal_h := minf(base_h, vp_size.y - 48.0)
	_panel.position = (vp_size - Vector2(modal_w, modal_h)) * 0.5
	_panel.size = Vector2(modal_w, modal_h)


func _sync_from_audio_manager() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	_syncing_sliders = true
	for bdef in BUS_DEFS:
		var bid: String = bdef["id"]
		if am.has_method("get_bus_volume_linear"):
			var v := clampf(float(am.call("get_bus_volume_linear", bid)), 0.0, 1.0)
			if _sliders.has(bid):
				(_sliders[bid] as HSlider).value = v
			if _pct_labels.has(bid):
				(_pct_labels[bid] as Label).text = "%d%%" % roundi(v * 100.0)
	_syncing_sliders = false
	_update_now_playing_label()


func _update_now_playing_label() -> void:
	if _now_playing_lbl == null:
		return
	var am := get_node_or_null("/root/AudioManager")
	if am == null or not am.has_method("get_current_bgm_key"):
		_now_playing_lbl.text = "当前曲目：—"
		return
	var cur_key := str(am.call("get_current_bgm_key"))
	if cur_key.is_empty():
		_now_playing_lbl.text = "当前曲目：已停止"
		return
	var cat: Dictionary = am.get("BGM_CATALOG") if am.get("BGM_CATALOG") != null else {}
	var meta: Dictionary = cat.get(cur_key, {})
	if meta.is_empty():
		_now_playing_lbl.text = "当前曲目：%s" % cur_key
	else:
		_now_playing_lbl.text = "当前曲目：%s — %s (%s)" % [meta.get("title", cur_key), meta.get("author", ""), meta.get("license_display", "")]


func _refresh_credits() -> void:
	if _credits_vbox == null:
		return
	for ch in _credits_vbox.get_children():
		ch.queue_free()

	var am := get_node_or_null("/root/AudioManager")
	if am == null or not am.has_method("get_all_audio_credits"):
		var empty_lbl := Label.new()
		empty_lbl.text = "音频管理器未挂载。"
		_credits_vbox.add_child(empty_lbl)
		return

	var ccby_hdr := Label.new()
	ccby_hdr.theme_type_variation = &"TitleLabel"
	ccby_hdr.add_theme_font_size_override("font_size", 18)
	ccby_hdr.text = "【必须署名曲目 · CC-BY 3.0】"
	_credits_vbox.add_child(ccby_hdr)

	var all_credits: Array = am.call("get_all_audio_credits")
	for item in all_credits:
		if str(item.get("license", "")).begins_with("CC-BY"):
			_add_credit_row(item)

	var cc0_hdr := Label.new()
	cc0_hdr.theme_type_variation = &"TitleLabel"
	cc0_hdr.add_theme_font_size_override("font_size", 18)
	cc0_hdr.text = "【公有领域免署名素材 · CC0 1.0】"
	_credits_vbox.add_child(cc0_hdr)

	for item in all_credits:
		if not str(item.get("license", "")).begins_with("CC-BY"):
			_add_credit_row(item)


func _add_credit_row(item: Dictionary) -> void:
	var row_lbl := Label.new()
	row_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row_lbl.add_theme_font_size_override("font_size", 15)
	var is_ccby := str(item.get("license", "")).begins_with("CC-BY")
	row_lbl.add_theme_color_override("font_color", Color("#4B280D") if is_ccby else Color("#3E3228"))
	row_lbl.text = "• [%s / %s] %s — %s (%s)\n  %s" % [
		item.get("category", ""),
		item.get("key", ""),
		item.get("title", ""),
		item.get("author", ""),
		item.get("license", ""),
		item.get("source_url", ""),
	]
	_credits_vbox.add_child(row_lbl)


func _on_slider_changed(val: float, bus_id: String) -> void:
	if _pct_labels.has(bus_id):
		(_pct_labels[bus_id] as Label).text = "%d%%" % roundi(val * 100.0)
	if _syncing_sliders:
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("set_bus_volume_linear"):
		am.call("set_bus_volume_linear", bus_id, val)


func _on_slider_drag_ended(_changed: bool, bus_id: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		var test_key := "confirm" if bus_id == "SFX" else "cursor_move"
		am.call("play_sfx", test_key, 0.02, -2.0)


func _on_audition_pressed(track_key: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("play_sfx"):
			am.call("play_sfx", "confirm", 0.02, -2.0)
		if am.has_method("play_bgm"):
			var fade_t := 0.25 if (track_key == "victory" or track_key == "game_over") else 0.55
			am.call("play_bgm", track_key, fade_t, false)
	_update_now_playing_label()


func _on_stop_bgm_pressed() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("stop_bgm"):
		am.call("stop_bgm", 0.35)
	if _now_playing_lbl != null:
		_now_playing_lbl.text = "当前曲目：已停止"


func _on_bgm_changed(_track_key: String, _meta: Dictionary) -> void:
	_update_now_playing_label()


func _on_bus_volume_changed(bus_name: String, linear_val: float) -> void:
	_syncing_sliders = true
	if _sliders.has(bus_name):
		(_sliders[bus_name] as HSlider).value = clampf(linear_val, 0.0, 1.0)
	if _pct_labels.has(bus_name):
		(_pct_labels[bus_name] as Label).text = "%d%%" % roundi(clampf(linear_val, 0.0, 1.0) * 100.0)
	_syncing_sliders = false
