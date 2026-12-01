extends Control
class_name TitleOverlay

signal start_requested
signal title_dismissed
signal audio_settings_requested

const CALLIGRAPHY_FONT_PATH := "res://assets/fonts/round5_ui/MaShanZheng-Regular.ttf"
const BODY_FONT_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
const EN_FONT_PATH := "res://assets/fonts/round5_ui/Bitter-Bold.ttf"

var _scrim: ColorRect = null
var _center_wrap: CenterContainer = null
var _card: PanelContainer = null
var _card_vbox: VBoxContainer = null
var _badge_lbl: Label = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _prompt_lbl: Label = null
var _controls_lbl: Label = null
var _audio_btn: Button = null

var _accept_input: bool = false
var _closing: bool = false
var _blocked: bool = false
var _ui_scale: float = 1.25
var _pulse_time: float = 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		if gs.get("ui_theme") != null and theme == null:
			theme = gs.get("ui_theme") as Theme
		if gs.get("ui_scale") != null:
			_ui_scale = clampf(float(gs.get("ui_scale")), 0.8, 1.8)
		if gs.has_signal("ui_scale_changed") and not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))
	_build_ui()
	_apply_ui_scale()


func _on_ui_scale_changed(new_scale: float) -> void:
	_ui_scale = clampf(new_scale, 0.8, 1.8)
	_apply_ui_scale()


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		_ui_scale = clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return _ui_scale


func _build_ui() -> void:
	if _card != null:
		return

	_scrim = ColorRect.new()
	_scrim.name = "TitleWarmScrim"
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.12, 0.08, 0.06, 0.30)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	_center_wrap = CenterContainer.new()
	_center_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center_wrap)

	_card = PanelContainer.new()
	_card.name = "MorningwindTitleCard"
	_card.theme_type_variation = &"SettlementPanel"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_wrap.add_child(_card)

	_card_vbox = VBoxContainer.new()
	_card_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_vbox)

	_badge_lbl = Label.new()
	_badge_lbl.theme_type_variation = &"HintLabel"
	_badge_lbl.text = "Windbell Hamlet  ·  可游玩序章版（ACT 0 · 晨风镇至北风古磨坊）"
	_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_lbl.add_theme_color_override("font_color", Color("#7D4A1F"))
	_card_vbox.add_child(_badge_lbl)

	_title_lbl = Label.new()
	_title_lbl.text = "晨风镇物语"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ResourceLoader.exists(CALLIGRAPHY_FONT_PATH):
		var cfont := ResourceLoader.load(CALLIGRAPHY_FONT_PATH) as Font
		if cfont != null:
			_title_lbl.add_theme_font_override("font", cfont)
	_title_lbl.add_theme_color_override("font_color", Color("#4B2810"))
	_title_lbl.add_theme_color_override("font_outline_color", Color("#FFF6DF"))
	_card_vbox.add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.text = "MORNINGWIND CHRONICLES  ·  ACT 0: PROLOGUE"
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ResourceLoader.exists(EN_FONT_PATH):
		var efont := ResourceLoader.load(EN_FONT_PATH) as Font
		if efont != null:
			_subtitle_lbl.add_theme_font_override("font", efont)
	_subtitle_lbl.add_theme_color_override("font_color", Color("#8A4B16"))
	_card_vbox.add_child(_subtitle_lbl)

	_card_vbox.add_child(HSeparator.new())

	_prompt_lbl = Label.new()
	_prompt_lbl.theme_type_variation = &"TitleLabel"
	_prompt_lbl.text = "—  按任意键开启序章冒险  —"
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ResourceLoader.exists(BODY_FONT_PATH):
		var bfont := ResourceLoader.load(BODY_FONT_PATH) as Font
		if bfont != null:
			_prompt_lbl.add_theme_font_override("font", bfont)
	_prompt_lbl.add_theme_color_override("font_color", Color("#5E3415"))
	_card_vbox.add_child(_prompt_lbl)

	_controls_lbl = Label.new()
	_controls_lbl.theme_type_variation = &"HintLabel"
	_controls_lbl.text = "[WASD] 移动   ·   [Shift] 奔跑   ·   [E / 空格] 对话互动   ·   [Tab] 赏析CG"
	_controls_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_lbl.add_theme_color_override("font_color", Color("#6E553D"))
	_card_vbox.add_child(_controls_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_vbox.add_child(btn_row)

	_audio_btn = Button.new()
	_audio_btn.name = "TitleAudioSettingsBtn"
	_audio_btn.theme_type_variation = &"SubCommandButton"
	_audio_btn.focus_mode = Control.FOCUS_NONE
	_audio_btn.text = "♪ [M] 音量设置与音乐署名"
	_audio_btn.pressed.connect(func():
		if not _closing and _accept_input:
			audio_settings_requested.emit()
	)
	btn_row.add_child(_audio_btn)


func _apply_ui_scale() -> void:
	if _card == null:
		return
	var sc := _get_ui_scale()
	var fit_sc := clampf(sc, 0.85, 1.55)
	_card.custom_minimum_size = Vector2(700.0 * fit_sc, 336.0 * fit_sc)
	if _card_vbox != null:
		_card_vbox.add_theme_constant_override("separation", roundi(14.0 * fit_sc))
	if _badge_lbl != null:
		_badge_lbl.add_theme_font_size_override("font_size", roundi(16.0 * fit_sc))
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", roundi(76.0 * fit_sc))
		_title_lbl.add_theme_constant_override("outline_size", roundi(6.0 * fit_sc))
	if _subtitle_lbl != null:
		_subtitle_lbl.add_theme_font_size_override("font_size", roundi(17.0 * fit_sc))
	if _prompt_lbl != null:
		_prompt_lbl.add_theme_font_size_override("font_size", roundi(24.0 * fit_sc))
	if _controls_lbl != null:
		_controls_lbl.add_theme_font_size_override("font_size", roundi(15.0 * fit_sc))
	if _audio_btn != null:
		_audio_btn.add_theme_font_size_override("font_size", roundi(16.0 * fit_sc))
		_audio_btn.custom_minimum_size = Vector2(240.0 * fit_sc, 38.0 * fit_sc)


func open_title() -> void:
	_build_ui()
	_apply_ui_scale()
	_closing = false
	_accept_input = false
	_blocked = false
	visible = true
	modulate.a = 0.0
	_card.pivot_offset = _card.get_combined_minimum_size() * 0.5
	_card.scale = Vector2(0.96, 0.96)

	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_card, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.24).timeout
	if is_inside_tree() and visible and not _closing:
		_accept_input = true


func close_title_immediate() -> void:
	_closing = false
	_accept_input = false
	visible = false


func set_input_blocked(blocked: bool) -> void:
	_blocked = blocked


func _process(delta: float) -> void:
	if not visible or _prompt_lbl == null:
		return
	_pulse_time += delta
	_prompt_lbl.modulate.a = 0.64 + 0.36 * (0.5 + 0.5 * sin(_pulse_time * 3.4))


func _input(event: InputEvent) -> void:
	if not visible or not _accept_input or _closing or _blocked:
		return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		if kev.keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK]:
			return
		if kev.keycode == KEY_M or kev.keycode == KEY_F10:
			audio_settings_requested.emit()
			get_viewport().set_input_as_handled()
			return
		_trigger_start()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
			return
		if _audio_btn != null and _audio_btn.get_global_rect().has_point(mb.global_position):
			return
		_trigger_start()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			_trigger_start()
			get_viewport().set_input_as_handled()


func _trigger_start() -> void:
	if _closing:
		return
	_closing = true
	_accept_input = false

	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", "confirm")

	start_requested.emit()

	_card.pivot_offset = _card.size * 0.5
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_card, "scale", Vector2(1.03, 1.03), 0.38)
	await tw.finished
	if not is_inside_tree():
		return
	visible = false
	_closing = false
	title_dismissed.emit()
